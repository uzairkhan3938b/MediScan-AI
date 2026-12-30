import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;

import 'xray_result.dart';

// MediScan AI - consistent light healthcare theme.
const Color kBackground = Color(0xFFF5F9FF);
const Color kSurface = Colors.white;
const Color kPrimary = Color(0xFF1676C8);
const Color kPrimaryDark = Color(0xFF10549B);
const Color kFracture = Color(0xFF7659D6);
const Color kText = Color(0xFF102F50);
const Color kSecondary = Color(0xFF71839B);
const Color kBorder = Color(0xFFDCEBFA);
const Color kPaleBlue = Color(0xFFEAF4FF);

class XrayUploadScreen extends StatefulWidget {
  const XrayUploadScreen({super.key});

  @override
  State<XrayUploadScreen> createState() => _XrayUploadScreenState();
}

class _XrayUploadScreenState extends State<XrayUploadScreen> {
  final ImagePicker _picker = ImagePicker();

  Uint8List? _imageBytes;
  bool _isLoading = false;
  String _analysisType = 'pneumonia';

  // Keep the existing working Flask API address and endpoint structure.
  static const String baseUrl = 'http://100.118.66.65:5000';

  String get apiUrl => _analysisType == 'pneumonia'
      ? '$baseUrl/predict/pneumonia'
      : '$baseUrl/predict/fracture';

  bool get isPneumonia => _analysisType == 'pneumonia';

  Color get selectedColor => isPneumonia ? kPrimary : kFracture;

  String get title =>
      isPneumonia ? 'Pneumonia Screening' : 'Bone Fracture Detection';

  String get imageGuidance => isPneumonia
      ? 'Upload a clear chest X-ray with both lungs visible.'
      : 'Upload a clear bone X-ray with the suspected area visible.';

  // ---------------------------------------------------------------------------
  // Image selection
  // ---------------------------------------------------------------------------

  Future<void> _pickImage() async {
    try {
      final XFile? file = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 95,
      );

      if (file == null) return;

      final bytes = await file.readAsBytes();
      if (!mounted) return;

      setState(() => _imageBytes = bytes);
    } catch (e) {
      if (!mounted) return;
      _showMessage('Unable to select image.\n$e', error: true);
    }
  }

  Future<void> _captureImage() async {
    try {
      final XFile? file = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 95,
      );

      if (file == null) return;

      final bytes = await file.readAsBytes();
      if (!mounted) return;

      setState(() => _imageBytes = bytes);
    } catch (e) {
      if (!mounted) return;
      _showMessage('Unable to capture image.\n$e', error: true);
    }
  }

  void _showImageSourceOptions() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return Container(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 26),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  height: 5,
                  width: 46,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD9E2EC),
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                const SizedBox(height: 22),
                const Text(
                  'Select Image Source',
                  style: TextStyle(
                    color: kText,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Choose an existing X-ray or take a new photo.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: kSecondary, fontSize: 13),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: _sourceButton(
                        icon: Icons.photo_library_rounded,
                        label: 'Gallery',
                        subtitle: 'Choose an image',
                        onTap: () {
                          Navigator.pop(sheetContext);
                          _pickImage();
                        },
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _sourceButton(
                        icon: Icons.camera_alt_rounded,
                        label: 'Camera',
                        subtitle: 'Take a new photo',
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
    required String label,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: kPaleBlue,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: _isLoading ? null : onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 19, horizontal: 8),
          child: Column(
            children: [
              Icon(icon, size: 30, color: kPrimary),
              const SizedBox(height: 9),
              Text(
                label,
                style: const TextStyle(
                  color: kText,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(color: kSecondary, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Analysis request - original endpoint, request field and result parameters
  // are intentionally retained.
  // ---------------------------------------------------------------------------

  Future<void> _analyze() async {
    if (_imageBytes == null) {
      _showMessage('Please select an X-ray image first.', error: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      final request = http.MultipartRequest('POST', Uri.parse(apiUrl));
      request.files.add(
        http.MultipartFile.fromBytes(
          'image',
          _imageBytes!,
          filename: 'xray.png',
        ),
      );

      final response = await request.send().timeout(
            const Duration(seconds: 120),
          );
      final body = await response.stream.bytesToString();

      if (!mounted) return;

      if (response.statusCode != 200) {
        setState(() => _isLoading = false);
        _showMessage(
          'Server Error ${response.statusCode}\n$body',
          error: true,
        );
        return;
      }

      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        throw Exception('Invalid response from AI server.');
      }

      final data = decoded;
      if (data['error'] != null) {
        throw Exception(data['error'].toString());
      }

      final prediction = _getString(data, 'prediction');
      final confidence = _getDouble(data, 'confidence');
      final normalProbability = _getDouble(data, 'normal_probability');
      final pneumoniaProbability = _getDouble(data, 'pneumonia_probability');
      final fractureProbability = _getDouble(data, 'fracture_probability');
      final noFractureProbability = _getDouble(data, 'no_fracture_probability');
      final rawPrediction = _getDouble(data, 'raw_prediction');
      final selectedImage = _imageBytes!;
      final selectedAnalysisType = _analysisType;

      setState(() => _isLoading = false);
      if (!mounted) return;

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => XrayResultScreen(
            analysisType: selectedAnalysisType,
            prediction: prediction,
            confidence: confidence,
            normalProbability: normalProbability,
            pneumoniaProbability: pneumoniaProbability,
            fractureProbability: fractureProbability,
            noFractureProbability: noFractureProbability,
            rawPrediction: rawPrediction,
            imageBytes: selectedImage,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showMessage('Could not connect to X-ray AI server.\n$e', error: true);
    }
  }

  String _getString(Map<String, dynamic> data, String key) {
    final value = data[key];
    return value == null ? 'Unknown' : value.toString();
  }

  double _getDouble(Map<String, dynamic> data, String key) {
    final value = data[key];
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  void _showMessage(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? const Color(0xFFD64545) : selectedColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        margin: const EdgeInsets.all(14),
      ),
    );
  }

  void _clearImage() {
    if (_isLoading) return;
    setState(() => _imageBytes = null);
  }

  void _changeAnalysisType(String type) {
    if (_isLoading || type == _analysisType) return;
    setState(() {
      _analysisType = type;
      _imageBytes = null;
    });
  }

  // ---------------------------------------------------------------------------
  // Screen layout
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBackground,
      appBar: AppBar(
        backgroundColor: kBackground,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          tooltip: 'Back',
          onPressed: _isLoading ? null : () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_rounded, color: kText),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 34,
              width: 34,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: kBorder),
              ),
              child: const Icon(
                Icons.health_and_safety_rounded,
                color: kPrimary,
                size: 22,
              ),
            ),
            const SizedBox(width: 9),
            const Text(
              'MediScan AI',
              style: TextStyle(
                color: kText,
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
              _heroSection(),
              const SizedBox(height: 22),
              _analysisTypeSelector(),
              const SizedBox(height: 22),
              _uploadCard(),
              const SizedBox(height: 16),
              _imageGuidanceCard(),
              const SizedBox(height: 22),
              _analyzeButton(),
              const SizedBox(height: 14),
              _privacyNote(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _heroSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 22, 18, 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFEAF5FF), Color(0xFFD5EAFE)],
        ),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0xFFD7EAFE)),
        boxShadow: [
          BoxShadow(
            color: kPrimary.withValues(alpha: 0.08),
            blurRadius: 22,
            offset: const Offset(0, 8),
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
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.82),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.auto_awesome_rounded, color: kPrimary, size: 14),
                      SizedBox(width: 5),
                      Text(
                        'AI-POWERED SCREENING',
                        style: TextStyle(
                          color: kPrimaryDark,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 13),
                Text(
                  'X-ray Analysis',
                  style: TextStyle(
                    color: kText,
                    fontSize: 23,
                    height: 1.1,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.7,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  isPneumonia
                      ? 'Screen chest X-rays for signs of pneumonia.'
                      : 'Check bone X-rays for possible fractures.',
                  style: const TextStyle(
                    color: Color(0xFF506987),
                    fontSize: 12,
                    height: 1.45,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 4,
            child: SizedBox(
              height: 112,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 104,
                    height: 104,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.7),
                      shape: BoxShape.circle,
                    ),
                  ),
                  Icon(
                    isPneumonia
                        ? Icons.air_rounded
                        : Icons.accessibility_new_rounded,
                    size: 83,
                    color: selectedColor,
                  ),
                  Positioned(
                    right: 1,
                    top: 3,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                      decoration: BoxDecoration(
                        color: selectedColor,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: [
                          BoxShadow(
                            color: selectedColor.withValues(alpha: 0.24),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Text(
                        'AI',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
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

  Widget _analysisTypeSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Choose Analysis Type',
          style: TextStyle(
            color: kText,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 11),
        Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: kBorder),
            boxShadow: [
              BoxShadow(
                color: kText.withValues(alpha: 0.035),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: _typeButton(
                  title: 'Pneumonia',
                  subtitle: 'Chest X-ray',
                  selected: isPneumonia,
                  color: kPrimary,
                  icon: Icons.air_rounded,
                  onTap: () => _changeAnalysisType('pneumonia'),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _typeButton(
                  title: 'Bone Fracture',
                  subtitle: 'Bone X-ray',
                  selected: !isPneumonia,
                  color: kFracture,
                  icon: Icons.accessibility_new_rounded,
                  onTap: () => _changeAnalysisType('fracture'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _typeButton({
    required String title,
    required String subtitle,
    required bool selected,
    required Color color,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: selected ? color : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: _isLoading ? null : onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 5),
          child: Column(
            children: [
              Icon(
                icon,
                color: selected ? Colors.white : color,
                size: 22,
              ),
              const SizedBox(height: 5),
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? Colors.white : kText,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  color: selected ? Colors.white.withValues(alpha: 0.86) : kSecondary,
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _uploadCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: kBorder),
        boxShadow: [
          BoxShadow(
            color: kText.withValues(alpha: 0.04),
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
                height: 38,
                width: 38,
                decoration: BoxDecoration(
                  color: selectedColor.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.cloud_upload_rounded, color: selectedColor, size: 21),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Upload your X-ray',
                      style: TextStyle(
                        color: kText,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Select an image to begin analysis',
                      style: TextStyle(color: kSecondary, fontSize: 11),
                    ),
                  ],
                ),
              ),
              if (_imageBytes != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F7EF),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_circle_rounded, color: Color(0xFF169B62), size: 13),
                      SizedBox(width: 4),
                      Text(
                        'Ready',
                        style: TextStyle(
                          color: Color(0xFF147A50),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 15),
          if (_imageBytes == null) _emptyUploadArea() else _selectedImagePreview(),
        ],
      ),
    );
  }

  Widget _emptyUploadArea() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(13, 22, 13, 18),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FBFF),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(
          color: selectedColor.withValues(alpha: 0.48),
          width: 1.2,
          style: BorderStyle.solid,
        ),
      ),
      child: Column(
        children: [
          Container(
            height: 62,
            width: 62,
            decoration: BoxDecoration(
              color: selectedColor.withValues(alpha: 0.09),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.cloud_upload_rounded, color: selectedColor, size: 34),
          ),
          const SizedBox(height: 12),
          Text(
            'Choose X-ray Image',
            style: TextStyle(
              color: kText,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Select from your gallery or capture a new photo',
            textAlign: TextAlign.center,
            style: TextStyle(color: kSecondary, fontSize: 11.5, height: 1.4),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _outlinedSourceAction(
                  icon: Icons.photo_library_outlined,
                  label: 'Gallery',
                  onTap: _pickImage,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _outlinedSourceAction(
                  icon: Icons.camera_alt_outlined,
                  label: 'Camera',
                  onTap: _captureImage,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          TextButton.icon(
            onPressed: _isLoading ? null : _showImageSourceOptions,
            icon: const Icon(Icons.more_horiz_rounded, size: 17),
            label: const Text('More upload options'),
            style: TextButton.styleFrom(
              foregroundColor: selectedColor,
              textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
              visualDensity: VisualDensity.compact,
            ),
          ),
        ],
      ),
    );
  }

  Widget _outlinedSourceAction({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return OutlinedButton.icon(
      onPressed: _isLoading ? null : onTap,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: kPrimaryDark,
        backgroundColor: Colors.white,
        side: const BorderSide(color: kBorder),
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
      ),
    );
  }

  Widget _selectedImagePreview() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Container(
            width: double.infinity,
            height: 265,
            color: const Color(0xFFF2F6FB),
            child: Image.memory(
              _imageBytes!,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) => const Center(
                child: Text('Unable to preview this image.'),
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
                  foregroundColor: kPrimaryDark,
                  side: const BorderSide(color: kBorder),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 10),
            TextButton.icon(
              onPressed: _isLoading ? null : _clearImage,
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              label: const Text('Remove'),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFD84B55),
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _imageGuidanceCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF4FF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFD7EAFE)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, color: kPrimary, size: 21),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Supported Images',
                  style: TextStyle(
                    color: kText,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  isPneumonia
                      ? 'Chest X-ray for pneumonia screening. Use a clear, complete image.'
                      : 'Bone X-ray for fracture detection. Keep the suspected bone area visible.',
                  style: const TextStyle(
                    color: Color(0xFF526B87),
                    fontSize: 11.5,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Accepted formats: JPG, JPEG and PNG',
                  style: TextStyle(
                    color: kPrimaryDark,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  imageGuidance,
                  style: const TextStyle(
                    color: kSecondary,
                    fontSize: 10.5,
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

  Widget _analyzeButton() {
    return SizedBox(
      width: double.infinity,
      height: 57,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: _isLoading
                ? [selectedColor.withValues(alpha: 0.65), selectedColor]
                : [selectedColor, isPneumonia ? const Color(0xFF36A8E8) : const Color(0xFF9A7BEA)],
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: selectedColor.withValues(alpha: 0.22),
              blurRadius: 15,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ElevatedButton(
          onPressed: _isLoading ? null : _analyze,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            disabledBackgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          child: _isLoading
              ? const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      height: 21,
                      width: 21,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2.2,
                      ),
                    ),
                    SizedBox(width: 11),
                    Text(
                      'Analyzing Image...',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                    ),
                  ],
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.auto_awesome_rounded, size: 20),
                    const SizedBox(width: 10),
                    Text(
                      isPneumonia ? 'Analyze X-ray' : 'Detect Fracture',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(width: 9),
                    const Icon(Icons.arrow_forward_rounded, size: 20),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _privacyNote() {
    return const Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.verified_user_outlined, color: Color(0xFF249B75), size: 15),
        SizedBox(width: 6),
        Flexible(
          child: Text(
            'Upload a clear medical image for AI-assisted screening.',
            textAlign: TextAlign.center,
            style: TextStyle(color: kSecondary, fontSize: 10.5),
          ),
        ),
      ],
    );
  }
}
