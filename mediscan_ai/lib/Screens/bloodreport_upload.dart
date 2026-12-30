import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;

import 'bloodreport_result.dart';

// MediScan AI healthcare theme.
const Color kBloodBackground = Color(0xFFF7FAFF);
const Color kBloodPrimary = Color(0xFF1676C8);
const Color kBloodPrimaryDark = Color(0xFF105AA5);
const Color kBloodTeal = Color(0xFF13A89E);
const Color kBloodText = Color(0xFF102F50);
const Color kBloodSecondary = Color(0xFF71839B);
const Color kBloodBorder = Color(0xFFDCEAF8);
const Color kBloodSoftTeal = Color(0xFFE8F8F5);

class BloodReportUploadScreen extends StatefulWidget {
  const BloodReportUploadScreen({super.key});

  @override
  State<BloodReportUploadScreen> createState() =>
      _BloodReportUploadScreenState();
}

class _BloodReportUploadScreenState extends State<BloodReportUploadScreen> {
  final ImagePicker _picker = ImagePicker();

  Uint8List? _imageBytes;
  bool _isLoading = false;

  // Keep the existing Flask endpoint unchanged.
 static const String apiUrl =
    'http://100.118.66.65:5002/predict/blood';

  // ---------------------------------------------------------------------------
  // IMAGE SELECTION
  // ---------------------------------------------------------------------------

  Future<void> _pickImage() async {
    if (_isLoading) return;

    try {
      final XFile? file = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 95,
      );

      if (file == null) return;

      final Uint8List bytes = await file.readAsBytes();
      if (!mounted) return;

      setState(() => _imageBytes = bytes);
    } catch (e) {
      _showMessage('Unable to select blood report.\n$e', error: true);
    }
  }

  Future<void> _captureImage() async {
    if (_isLoading) return;

    try {
      final XFile? file = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 95,
      );

      if (file == null) return;

      final Uint8List bytes = await file.readAsBytes();
      if (!mounted) return;

      setState(() => _imageBytes = bytes);
    } catch (e) {
      _showMessage('Unable to capture blood report.\n$e', error: true);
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
                    color: const Color(0xFFDCE4ED),
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                const SizedBox(height: 22),
                const Text(
                  'Choose Report Source',
                  style: TextStyle(
                    color: kBloodText,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: _sourceButton(
                        icon: Icons.photo_library_rounded,
                        title: 'Gallery',
                        subtitle: 'Choose an image',
                        onTap: () {
                          Navigator.pop(sheetContext);
                          _pickImage();
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _sourceButton(
                        icon: Icons.camera_alt_rounded,
                        title: 'Camera',
                        subtitle: 'Take a photo',
                        onTap: () {
                          Navigator.pop(sheetContext);
                          _captureImage();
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

  Widget _sourceButton({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: const Color(0xFFF2F8FF),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 19, horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: kBloodBorder),
          ),
          child: Column(
            children: [
              Icon(icon, color: kBloodPrimary, size: 30),
              const SizedBox(height: 9),
              Text(
                title,
                style: const TextStyle(
                  color: kBloodText,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: kBloodSecondary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // BLOOD REPORT ANALYSIS - API AND RESPONSE HANDLING PRESERVED
  // ---------------------------------------------------------------------------

  Future<void> _analyze() async {
    if (_imageBytes == null) {
      _showMessage('Please select a blood report first.', error: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      debugPrint('====================================');
      debugPrint('Sending blood report to server');
      debugPrint('API: $apiUrl');
      debugPrint('====================================');

      final request = http.MultipartRequest('POST', Uri.parse(apiUrl));
      request.files.add(
        http.MultipartFile.fromBytes(
          'image',
          _imageBytes!,
          filename: 'blood_report.png',
        ),
      );

      final response = await request.send().timeout(
        const Duration(seconds: 120),
      );
      final String body = await response.stream.bytesToString();

      debugPrint('Blood server status: ${response.statusCode}');
      debugPrint('Blood server response: $body');

      if (!mounted) return;

      if (response.statusCode != 200) {
        String message = 'Server Error ${response.statusCode}';

        try {
          final dynamic decoded = jsonDecode(body);
          if (decoded is Map && decoded['error'] != null) {
            message = decoded['error'].toString();
          }
        } catch (_) {
          // Retain the server status message when the body is not JSON.
        }

        setState(() => _isLoading = false);
        _showMessage(message, error: true);
        return;
      }

      final dynamic decoded = jsonDecode(body);
      if (decoded is! Map) {
        throw Exception('Invalid response received from Blood AI server.');
      }

      final Map<String, dynamic> data = Map<String, dynamic>.from(decoded);
      if (data['error'] != null) {
        throw Exception(data['error'].toString());
      }

      final String prediction = data['prediction']?.toString() ?? 'Unknown';
      final double confidence = _getDouble(data, 'confidence');
      final Map<String, dynamic> probabilities =
          _getMap(data, 'probabilities');
      final Map<String, dynamic> cbcValues = _getMap(data, 'cbc_values');
      final String ocrText = data['ocr_text']?.toString() ?? '';

      debugPrint('Prediction: $prediction');
      debugPrint('Confidence: $confidence');
      debugPrint('CBC Values: $cbcValues');
      debugPrint('OCR Text: $ocrText');

      setState(() => _isLoading = false);
      if (!mounted) return;

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => BloodReportResultScreen(
            prediction: prediction,
            confidence: confidence,
            probabilities: probabilities,
            cbcValues: cbcValues,
            ocrText: ocrText,
            imageBytes: _imageBytes!,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      setState(() => _isLoading = false);
      debugPrint('Blood analysis error: $e');
      _showMessage('Could not connect to Blood AI server.\n$e', error: true);
    }
  }

  double _getDouble(Map<String, dynamic> data, String key) {
    final dynamic value = data[key];
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  Map<String, dynamic> _getMap(Map<String, dynamic> data, String key) {
    final dynamic value = data[key];
    if (value is Map) return Map<String, dynamic>.from(value);
    return <String, dynamic>{};
  }

  void _showMessage(String message, {bool error = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? Colors.red.shade700 : kBloodPrimary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _clearImage() {
    if (_isLoading) return;
    setState(() => _imageBytes = null);
  }

  // ---------------------------------------------------------------------------
  // SCREEN UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBloodBackground,
      appBar: AppBar(
        backgroundColor: kBloodBackground,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: kBloodText,
            size: 19,
          ),
        ),
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.health_and_safety_rounded,
                color: kBloodPrimary, size: 23),
            SizedBox(width: 7),
            Text(
              'MediScan AI',
              style: TextStyle(
                color: kBloodText,
                fontWeight: FontWeight.w800,
                fontSize: 18,
                letterSpacing: -0.3,
              ),
            ),
          ],
        ),
        actions: const [SizedBox(width: 48)],
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeroCard(),
              const SizedBox(height: 20),
              _buildUploadCard(),
              const SizedBox(height: 16),
              _buildGuidanceCard(),
              const SizedBox(height: 23),
              _buildAnalyzeButton(),
              const SizedBox(height: 14),
              const Text(
                'Your report is processed securely for AI-assisted analysis.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: kBloodSecondary,
                  fontSize: 11.5,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(21, 22, 18, 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFEAF4FF), Color(0xFFDDF5F1)],
        ),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0xFFD6EAF6)),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.8),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.auto_awesome_rounded,
                          color: kBloodPrimary, size: 13),
                      SizedBox(width: 5),
                      Text(
                        'AI-POWERED',
                        style: TextStyle(
                          color: kBloodPrimaryDark,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 13),
                const Text(
                  'Blood Report\nAnalysis',
                  style: TextStyle(
                    color: kBloodText,
                    fontSize: 23,
                    height: 1.12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(height: 9),
                const Text(
                  'Upload your CBC report to get AI-assisted insights.',
                  style: TextStyle(
                    color: kBloodSecondary,
                    fontSize: 12.5,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 4,
            child: SizedBox(
              height: 132,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    height: 112,
                    width: 112,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.58),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const Icon(
                    Icons.bloodtype_rounded,
                    size: 88,
                    color: Color(0xFFE85B6A),
                  ),
                  Positioned(
                    right: 0,
                    top: 5,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(13),
                        boxShadow: [
                          BoxShadow(
                            color: kBloodPrimary.withOpacity(0.12),
                            blurRadius: 12,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.biotech_rounded,
                        color: kBloodTeal,
                        size: 22,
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

  Widget _buildUploadCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: kBloodBorder),
        boxShadow: [
          BoxShadow(
            color: kBloodText.withOpacity(0.045),
            blurRadius: 20,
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
                height: 38,
                width: 38,
                decoration: BoxDecoration(
                  color: kBloodSoftTeal,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.file_upload_outlined,
                  color: kBloodTeal,
                  size: 21,
                ),
              ),
              const SizedBox(width: 11),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Upload Blood Report',
                      style: TextStyle(
                        color: kBloodText,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Select a clear image of your CBC report',
                      style: TextStyle(
                        color: kBloodSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_imageBytes == null)
            _buildEmptyUploadArea()
          else
            _buildSelectedImage(),
        ],
      ),
    );
  }

  Widget _buildEmptyUploadArea() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 23, 14, 19),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FCFF),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(
          color: const Color(0xFFB9D8EE),
          width: 1.3,
        ),
      ),
      child: Column(
        children: [
          Container(
            height: 58,
            width: 58,
            decoration: BoxDecoration(
              color: kBloodPrimary.withOpacity(0.09),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.cloud_upload_rounded,
              color: kBloodPrimary,
              size: 31,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Choose Your Report Image',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: kBloodText,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Upload a readable CBC blood test report',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: kBloodSecondary,
              fontSize: 11.5,
            ),
          ),
          const SizedBox(height: 17),
          Row(
            children: [
              Expanded(
                child: _uploadSourceButton(
                  icon: Icons.photo_library_outlined,
                  label: 'Gallery',
                  onTap: _pickImage,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _uploadSourceButton(
                  icon: Icons.camera_alt_outlined,
                  label: 'Camera',
                  onTap: _captureImage,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _uploadSourceButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return OutlinedButton.icon(
      onPressed: _isLoading ? null : onTap,
      icon: Icon(icon, size: 19),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: kBloodPrimary,
        backgroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 7),
        side: const BorderSide(color: Color(0xFFD1E5F5)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
        ),
        textStyle: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildSelectedImage() {
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Container(
            height: 280,
            width: double.infinity,
            color: const Color(0xFFF4F8FC),
            child: Image.memory(
              _imageBytes!,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Center(
                child: Text(
                  'Unable to preview this image',
                  style: TextStyle(color: kBloodSecondary),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _isLoading ? null : _showImageSourceOptions,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Change Image'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: kBloodPrimary,
                  side: const BorderSide(color: kBloodPrimary),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            IconButton(
              onPressed: _isLoading ? null : _clearImage,
              tooltip: 'Remove image',
              style: IconButton.styleFrom(
                backgroundColor: const Color(0xFFFFEEEE),
                foregroundColor: Colors.red.shade700,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
              icon: const Icon(Icons.delete_outline_rounded),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildGuidanceCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF7FF),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: const Color(0xFFDCEBFA)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: kBloodPrimary, size: 21),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'For best results',
                  style: TextStyle(
                    color: kBloodText,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Make sure the report is well-lit, in focus, and all CBC values and labels are visible. Supported formats: PNG, JPG and JPEG.',
                  style: TextStyle(
                    color: kBloodSecondary,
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

  Widget _buildAnalyzeButton() {
    return Container(
      height: 57,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [kBloodPrimary, kBloodPrimaryDark],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: kBloodPrimary.withOpacity(0.22),
            blurRadius: 15,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ElevatedButton.icon(
        onPressed: _isLoading ? null : _analyze,
        icon: _isLoading
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2.2,
                ),
              )
            : const Icon(Icons.science_rounded, size: 21),
        label: Text(
          _isLoading ? 'Analyzing Report...' : 'Analyze Blood Report',
          style: const TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          disabledBackgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          disabledForegroundColor: Colors.white,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }
}
