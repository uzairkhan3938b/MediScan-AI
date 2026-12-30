import 'package:flutter/material.dart';

// ============================================================
// AI MEDICAL SUMMARY SCREEN
// ============================================================

class AiMedicalSummaryScreen extends StatefulWidget {
  final String summary;

  const AiMedicalSummaryScreen({
    super.key,
    required this.summary,
  });

  @override
  State<AiMedicalSummaryScreen> createState() =>
      _AiMedicalSummaryScreenState();
}

// ============================================================
// COLORS
// ============================================================

const Color kAiBackground = Color(0xFFF5F7FB);
const Color kAiPrimary = Color(0xFF5B6EF5);
const Color kAiText = Color(0xFF202235);
const Color kAiSecondary = Color(0xFF74788F);
const Color kAiBorder = Color(0xFFE8EAF1);

const Color kAiBlue = Color(0xFF3B82F6);
const Color kAiRed = Color(0xFFE25555);
const Color kAiGreen = Color(0xFF2EAD72);
const Color kAiOrange = Color(0xFFF29B38);
const Color kAiPurple = Color(0xFF8B5CF6);

// ============================================================
// STATE
// ============================================================

class _AiMedicalSummaryScreenState
    extends State<AiMedicalSummaryScreen> {

  String overview = '';
  String xray = '';
  String blood = '';
  String ecg = '';
  String observations = '';
  String timeline = '';
  String safety = '';

  @override
  void initState() {
    super.initState();
    _parseSummary();
  }

  // ==========================================================
  // PARSE SUMMARY
  // ==========================================================

  void _parseSummary() {
    final String raw = widget.summary.trim();

    overview = _getSection(
      raw,
      [
        'Overall Overview',
        'Overall Review',
        'Overall Summary',
      ],
    );

    xray = _getSection(
      raw,
      [
        'X-Ray Findings',
        'X Ray Findings',
        'X-Ray',
      ],
    );

    blood = _getSection(
      raw,
      [
        'Blood Report Findings',
        'Blood Findings',
        'Blood Report',
      ],
    );

    ecg = _getSection(
      raw,
      [
        'ECG Findings',
        'ECG',
      ],
    );

    observations = _getSection(
      raw,
      [
        'Important Observations',
        'Key Findings',
        'Important Findings',
      ],
    );

    timeline = _getSection(
      raw,
      [
        'Timeline',
        'Medical Timeline',
      ],
    );

    safety = _getSection(
      raw,
      [
        'Medical Safety Note',
        'Safety Note',
      ],
    );

    // If no sections were detected,
    // show the AI response as the overall review.
    if (overview.isEmpty &&
        xray.isEmpty &&
        blood.isEmpty &&
        ecg.isEmpty &&
        observations.isEmpty &&
        timeline.isEmpty &&
        safety.isEmpty) {
      overview = _cleanText(raw);
    }
  }

  // ==========================================================
  // GET SECTION
  // ==========================================================

  String _getSection(
    String text,
    List<String> titles,
  ) {
    final String lowerText = text.toLowerCase();

    String? selectedTitle;
    int selectedIndex = -1;

    for (final String title in titles) {
      final int index =
          lowerText.indexOf(title.toLowerCase());

      if (index >= 0) {
        selectedTitle = title;
        selectedIndex = index;
        break;
      }
    }

    if (selectedTitle == null) {
      return '';
    }

    final int start =
        selectedIndex + selectedTitle.length;

    String remaining = text.substring(start);

    final List<String> allTitles = [
      'Overall Overview',
      'Overall Review',
      'Overall Summary',
      'X-Ray Findings',
      'X Ray Findings',
      'Blood Report Findings',
      'Blood Findings',
      'Blood Report',
      'ECG Findings',
      'Important Observations',
      'Key Findings',
      'Important Findings',
      'Timeline',
      'Medical Timeline',
      'Medical Safety Note',
      'Safety Note',
    ];

    int end = remaining.length;

    final String lowerRemaining =
        remaining.toLowerCase();

    for (final String title in allTitles) {
      final int index =
          lowerRemaining.indexOf(
        title.toLowerCase(),
      );

      if (index >= 0 && index < end) {
        end = index;
      }
    }

    remaining =
        remaining.substring(0, end);

    return _cleanText(remaining);
  }

  // ==========================================================
  // CLEAN AI TEXT
  // ==========================================================

  String _cleanText(String text) {
    String value = text.trim();

    // Remove markdown symbols manually.
    value = value.replaceAll('###', '');
    value = value.replaceAll('##', '');
    value = value.replaceAll('#', '');

    value = value.replaceAll('**', '');
    value = value.replaceAll('__', '');

    value = value.replaceAll('```', '');

    // Clean lines.
    final List<String> lines =
        value.split('\n');

    final List<String> cleanedLines = [];

    for (String line in lines) {
      line = line.trim();

      if (line.isEmpty) {
        continue;
      }

      line = _removeBullet(line);

      if (line.isNotEmpty) {
        cleanedLines.add(line);
      }
    }

    return cleanedLines.join('\n').trim();
  }

  // ==========================================================
  // REMOVE BULLET
  // ==========================================================

  String _removeBullet(String text) {
    String value = text.trim();

    const List<String> bullets = [
      '•',
      '●',
      '○',
      '▪',
      '▫',
      '◦',
      '-',
      '*',
    ];

    for (final String bullet in bullets) {
      if (value.startsWith(bullet)) {
        value =
            value.substring(bullet.length).trim();
        break;
      }
    }

    // Remove numbered bullets.
    int position = 0;

    while (position < value.length &&
        _isDigit(value[position])) {
      position++;
    }

    if (position > 0 &&
        position < value.length &&
        (value[position] == '.' ||
            value[position] == ')')) {
      value =
          value.substring(position + 1).trim();
    }

    return value;
  }

  bool _isDigit(String value) {
    return value == '0' ||
        value == '1' ||
        value == '2' ||
        value == '3' ||
        value == '4' ||
        value == '5' ||
        value == '6' ||
        value == '7' ||
        value == '8' ||
        value == '9';
  }

  // ==========================================================
  // BUILD
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kAiBackground,
      body: SafeArea(
        child: Column(
          children: [
            _header(),

            Expanded(
              child: SingleChildScrollView(
                physics:
                    const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  16,
                  18,
                  16,
                  30,
                ),
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.stretch,
                  children: [

                    // OVERALL REVIEW
                    _overallReview(),

                    const SizedBox(height: 16),

                    // REPORT STATUS
                    _reportsStatus(),

                    if (xray.isNotEmpty ||
                        blood.isNotEmpty ||
                        ecg.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      _medicalFindings(),
                    ],

                    if (observations.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      _keyFindings(),
                    ],

                    if (timeline.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      _timelineCard(),
                    ],

                    const SizedBox(height: 16),

                    _nextSteps(),

                    const SizedBox(height: 16),

                    _safetyCard(),

                    const SizedBox(height: 22),

                    _footer(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }


  // ==========================================================
  // HEADER
  // ==========================================================

  Widget _header() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10, 12, 18, 22),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [kAiPrimary, kAiPurple],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(28),
          bottomRight: Radius.circular(28),
        ),
      ),
      child: Row(
        children: [
          Container(
            height: 42,
            width: 42,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.14),
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withOpacity(0.18),
              ),
            ),
            child: IconButton(
              padding: EdgeInsets.zero,
              onPressed: () => Navigator.pop(context),
              icon: const Icon(
                Icons.arrow_back_ios_new_rounded,
                color: Colors.white,
                size: 17,
              ),
            ),
          ),
          const SizedBox(width: 13),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AI Medical Summary',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.1,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'A clear overview of your medical reports',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11.5,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          Container(
            height: 42,
            width: 42,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.14),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: Colors.white,
              size: 21,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // OVERALL REVIEW
  // ==========================================================

  Widget _overallReview() {
    final String status = _overallStatus();
    final Color color = _statusColor(status);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [kAiPrimary, kAiPurple],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(23),
        boxShadow: [
          BoxShadow(
            color: kAiPrimary.withOpacity(0.17),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 46,
                width: 46,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Icon(
                  Icons.health_and_safety_rounded,
                  color: Colors.white,
                  size: 25,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Overall Review',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Your health information at a glance',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.auto_awesome_rounded,
                color: Colors.white70,
                size: 21,
              ),
            ],
          ),
          const SizedBox(height: 17),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 13,
            ),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.13),
              borderRadius: BorderRadius.circular(17),
              border: Border.all(
                color: Colors.white.withOpacity(0.12),
              ),
            ),
            child: Row(
              children: [
                Container(
                  height: 40,
                  width: 40,
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.22),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _statusIcon(status),
                    color: Colors.white,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Overall Status',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 10.5,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        status,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'AI REVIEW',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            _shortOverview(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.8,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
  // ==========================================================
  // REPORTS STATUS
  // ==========================================================

  Widget _reportsStatus() {
    final List<Widget> items = [];

    if (xray.isNotEmpty) {
      items.add(
        _statusTile(
          icon: Icons.medical_information_rounded,
          title: 'X-Ray',
          status: _findingStatus(xray),
          color: kAiBlue,
        ),
      );
    }

    if (blood.isNotEmpty) {
      items.add(
        _statusTile(
          icon: Icons.bloodtype_rounded,
          title: 'Blood Report',
          status: _findingStatus(blood),
          color: kAiRed,
        ),
      );
    }

    if (ecg.isNotEmpty) {
      items.add(
        _statusTile(
          icon: Icons.monitor_heart_rounded,
          title: 'ECG',
          status: _findingStatus(ecg),
          color: kAiGreen,
        ),
      );
    }

    if (items.isEmpty) {
      return const SizedBox.shrink();
    }

    return _card(
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [

          _title(
            icon: Icons.assignment_rounded,
            title: 'Reports Reviewed',
            color: kAiPrimary,
          ),

          const SizedBox(height: 14),

          ...items,
        ],
      ),
    );
  }

  // ==========================================================
  // STATUS TILE
  // ==========================================================

  Widget _statusTile({
    required IconData icon,
    required String title,
    required String status,
    required Color color,
  }) {
    final Color statusColor =
        _statusColor(status);

    return Container(
      margin:
          const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color:
            color.withOpacity(0.055),
        borderRadius:
            BorderRadius.circular(15),
        border: Border.all(
          color:
              color.withOpacity(0.10),
        ),
      ),
      child: Row(
        children: [

          Container(
            height: 42,
            width: 42,
            decoration: BoxDecoration(
              color:
                  color.withOpacity(0.10),
              borderRadius:
                  BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              color: color,
              size: 22,
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: kAiText,
                fontSize: 13.5,
                fontWeight:
                    FontWeight.w700,
              ),
            ),
          ),

          Container(
            padding:
                const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color:
                  statusColor.withOpacity(0.10),
              borderRadius:
                  BorderRadius.circular(20),
            ),
            child: Text(
              status,
              style: TextStyle(
                color: statusColor,
                fontSize: 10,
                fontWeight:
                    FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // MEDICAL FINDINGS
  // ==========================================================

  Widget _medicalFindings() {
    return _card(
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [

          _title(
            icon: Icons.analytics_rounded,
            title: 'Medical Findings',
            color: kAiPrimary,
          ),

          const SizedBox(height: 15),

          if (xray.isNotEmpty)
            _finding(
              title: 'X-Ray',
              icon: Icons.medical_information_rounded,
              color: kAiBlue,
              content: xray,
            ),

          if (xray.isNotEmpty &&
              (blood.isNotEmpty ||
                  ecg.isNotEmpty))
            const SizedBox(height: 12),

          if (blood.isNotEmpty)
            _finding(
              title: 'Blood Report',
              icon: Icons.bloodtype_rounded,
              color: kAiRed,
              content: blood,
            ),

          if (blood.isNotEmpty &&
              ecg.isNotEmpty)
            const SizedBox(height: 12),

          if (ecg.isNotEmpty)
            _finding(
              title: 'ECG',
              icon: Icons.monitor_heart_rounded,
              color: kAiGreen,
              content: ecg,
            ),
        ],
      ),
    );
  }

  // ==========================================================
  // FINDING
  // ==========================================================

  Widget _finding({
    required String title,
    required IconData icon,
    required Color color,
    required String content,
  }) {
    final String status =
        _findingStatus(content);

    final Color statusColor =
        _statusColor(status);

    

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
            BorderRadius.circular(17),
        border: Border.all(
          color: kAiBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [

          Row(
            children: [

              Container(
                height: 40,
                width: 40,
                decoration: BoxDecoration(
                  color:
                      color.withOpacity(0.10),
                  borderRadius:
                      BorderRadius.circular(11),
                ),
                child: Icon(
                  icon,
                  color: color,
                  size: 21,
                ),
              ),

              const SizedBox(width: 11),

              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: kAiText,
                    fontSize: 14.5,
                    fontWeight:
                        FontWeight.w800,
                  ),
                ),
              ),

              Icon(
                _statusIcon(status),
                color: statusColor,
                size: 20,
              ),
            ],
          ),

          const SizedBox(height: 12),

          Text(
            _shortFinding(content),
            style: const TextStyle(
              color: kAiText,
              fontSize: 12.7,
              height: 1.55,
            ),
          ),

         
        ],
      ),
    );
  }

  // ==========================================================
  // CONFIDENCE
  // ==========================================================

  Widget _confidence(
    double value,
    Color color,
  ) {
    final double progress =
        (value / 100).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [

        Row(
          children: [

            const Expanded(
              child: Text(
                'AI Confidence',
                style: TextStyle(
                  color: kAiSecondary,
                  fontSize: 10.5,
                  fontWeight:
                      FontWeight.w600,
                ),
              ),
            ),

            Text(
              '${value.toStringAsFixed(1)}%',
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight:
                    FontWeight.w800,
              ),
            ),
          ],
        ),

        const SizedBox(height: 7),

        ClipRRect(
          borderRadius:
              BorderRadius.circular(10),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 7,
            backgroundColor:
                color.withOpacity(0.10),
            valueColor:
                AlwaysStoppedAnimation<Color>(
              color,
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // KEY FINDINGS
  // ==========================================================

  Widget _keyFindings() {
    final List<String> items =
        _items(observations);

    if (items.isEmpty) {
      return const SizedBox.shrink();
    }

    return _card(
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [

          _title(
            icon: Icons.lightbulb_rounded,
            title: 'Key Findings',
            color: kAiOrange,
          ),

          const SizedBox(height: 14),

          ...items.take(4).map(
            (item) {
              return Container(
                margin:
                    const EdgeInsets.only(
                  bottom: 9,
                ),
                padding:
                    const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color:
                      kAiOrange.withOpacity(0.06),
                  borderRadius:
                      BorderRadius.circular(13),
                ),
                child: Row(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [

                    Container(
                      height: 7,
                      width: 7,
                      margin:
                          const EdgeInsets.only(
                        top: 6,
                      ),
                      decoration:
                          const BoxDecoration(
                        color: kAiOrange,
                        shape: BoxShape.circle,
                      ),
                    ),

                    const SizedBox(width: 10),

                    Expanded(
                      child: Text(
                        _removeBullet(item),
                        style:
                            const TextStyle(
                          color: kAiText,
                          fontSize: 12.5,
                          height: 1.5,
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
  // TIMELINE
  // ==========================================================

  Widget _timelineCard() {
    final List<String> items =
        _items(timeline);

    if (items.isEmpty) {
      return const SizedBox.shrink();
    }

    return _card(
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [

          _title(
            icon: Icons.timeline_rounded,
            title: 'Medical Timeline',
            color: kAiPurple,
          ),

          const SizedBox(height: 16),

          ...items.take(5).toList().asMap().entries.map(
            (entry) {
              final int index =
                  entry.key;

              final bool last =
                  index ==
                      items.take(5).length - 1;

              return Row(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [

                  SizedBox(
                    width: 24,
                    child: Column(
                      children: [

                        Container(
                          height: 16,
                          width: 16,
                          decoration:
                              const BoxDecoration(
                            color: kAiPurple,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            color: Colors.white,
                            size: 10,
                          ),
                        ),

                        if (!last)
                          Container(
                            width: 2,
                            height: 38,
                            color: kAiBorder,
                          ),
                      ],
                    ),
                  ),

                  const SizedBox(width: 8),

                  Expanded(
                    child: Container(
                      margin:
                          const EdgeInsets.only(
                        bottom: 12,
                      ),
                      padding:
                          const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color:
                            kAiPurple.withOpacity(0.055),
                        borderRadius:
                            BorderRadius.circular(13),
                      ),
                      child: Text(
                        _removeBullet(entry.value),
                        style:
                            const TextStyle(
                          color: kAiText,
                          fontSize: 12.3,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // WHAT TO DO NEXT
  // ==========================================================

  Widget _nextSteps() {
    return _card(
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [

          _title(
            icon: Icons.directions_rounded,
            title: 'What To Do Next',
            color: kAiGreen,
          ),

          const SizedBox(height: 15),

          _step(
            'Review the results and keep your medical records updated.',
          ),

          _step(
            'Discuss unusual or concerning findings with a healthcare professional.',
          ),

          _step(
            'If symptoms become severe or worsen, seek appropriate medical care.',
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // STEP
  // ==========================================================

  Widget _step(String text) {
    return Container(
      margin:
          const EdgeInsets.only(bottom: 10),
      padding:
          const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color:
            kAiGreen.withOpacity(0.055),
        borderRadius:
            BorderRadius.circular(13),
      ),
      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [

          Container(
            height: 25,
            width: 25,
            decoration: BoxDecoration(
              color:
                  kAiGreen.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.arrow_forward_rounded,
              color: kAiGreen,
              size: 14,
            ),
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: kAiText,
                fontSize: 12.3,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // SAFETY
  // ==========================================================

  Widget _safetyCard() {
    final String message =
        safety.isNotEmpty
            ? _shortFinding(safety)
            : 'This AI summary is based on the available medical records and is intended to help you understand your results. It does not replace professional medical advice.';

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color:
            const Color(0xFFFFF7EA),
        borderRadius:
            BorderRadius.circular(17),
        border: Border.all(
          color:
              kAiOrange.withOpacity(0.15),
        ),
      ),
      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [

          Container(
            height: 38,
            width: 38,
            decoration: BoxDecoration(
              color:
                  kAiOrange.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.shield_outlined,
              color: kAiOrange,
              size: 21,
            ),
          ),

          const SizedBox(width: 11),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [

                const Text(
                  'Medical Safety Note',
                  style: TextStyle(
                    color: kAiText,
                    fontSize: 13.5,
                    fontWeight:
                        FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  message,
                  style: const TextStyle(
                    color: kAiSecondary,
                    fontSize: 11.2,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // FOOTER
  // ==========================================================

  Widget _footer() {
    return Column(
      children: [

        Container(
          height: 40,
          width: 40,
          decoration: BoxDecoration(
            color:
                kAiPrimary.withOpacity(0.08),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.auto_awesome_rounded,
            color: kAiPrimary,
            size: 20,
          ),
        ),

        const SizedBox(height: 8),

        const Text(
          'Generated by MediScan AI',
          style: TextStyle(
            color: kAiSecondary,
            fontSize: 11.5,
            fontWeight:
                FontWeight.w700,
          ),
        ),

        const SizedBox(height: 3),

        const Text(
          'Please discuss important findings with a healthcare professional.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: kAiSecondary,
            fontSize: 10.5,
          ),
        ),
      ],
    );
  }


  // ==========================================================
  // GENERIC CARD
  // ==========================================================

  Widget _card({
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: kAiBorder,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF26345D).withOpacity(0.035),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: child,
    );
  }
  // ==========================================================
  // TITLE
  // ==========================================================

  Widget _title({
    required IconData icon,
    required String title,
    required Color color,
  }) {
    return Row(
      children: [

        Container(
          height: 40,
          width: 40,
          decoration: BoxDecoration(
            color:
                color.withOpacity(0.10),
            borderRadius:
                BorderRadius.circular(11),
          ),
          child: Icon(
            icon,
            color: color,
            size: 21,
          ),
        ),

        const SizedBox(width: 11),

        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: kAiText,
              fontSize: 16,
              fontWeight:
                  FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // OVERALL STATUS
  // ==========================================================

  String _overallStatus() {
    final String text =
        '$overview $xray $blood $ecg $observations'
            .toLowerCase();

    if (_containsAny(
      text,
      [
        'critical',
        'severe',
        'pneumonia',
        'fracture',
        'abnormal ecg',
        'abnormal',
        'high risk',
      ],
    )) {
      return 'Needs Attention';
    }

    if (_containsAny(
      text,
      [
        'borderline',
        'elevated',
        'monitor',
        'low level',
        'high level',
        'mild',
        'slightly high',
        'slightly low',
      ],
    )) {
      return 'Monitor';
    }

    return 'Generally Stable';
  }

  // ==========================================================
  // FINDING STATUS
  // ==========================================================

  String _findingStatus(String text) {
    final String value =
        text.toLowerCase();

    if (_containsAny(
      value,
      [
        'critical',
        'severe',
        'pneumonia',
        'fracture',
        'abnormal',
        'high risk',
      ],
    )) {
      return 'Needs Attention';
    }

    if (_containsAny(
      value,
      [
        'borderline',
        'elevated',
        'monitor',
        'mild',
        'slightly high',
        'slightly low',
      ],
    )) {
      return 'Monitor';
    }

    return 'Normal';
  }

  // ==========================================================
  // STATUS COLOR
  // ==========================================================

  Color _statusColor(String status) {
    final String value =
        status.toLowerCase();

    if (value.contains('attention')) {
      return kAiRed;
    }

    if (value.contains('monitor')) {
      return kAiOrange;
    }

    return kAiGreen;
  }

  // ==========================================================
  // STATUS ICON
  // ==========================================================

  IconData _statusIcon(String status) {
    final String value =
        status.toLowerCase();

    if (value.contains('attention')) {
      return Icons.warning_rounded;
    }

    if (value.contains('monitor')) {
      return Icons.visibility_rounded;
    }

    return Icons.check_rounded;
  }

  // ==========================================================
  // CONTAINS ANY
  // ==========================================================

  bool _containsAny(
    String text,
    List<String> words,
  ) {
    for (final String word in words) {
      if (text.contains(word)) {
        return true;
      }
    }

    return false;
  }

  // ==========================================================
  // SHORT OVERVIEW
  // ==========================================================

  String _shortOverview() {
    if (overview.isEmpty) {
      return 'The available medical records have been reviewed. The information below provides a simple overview of the available results.';
    }

    final String cleaned =
        _cleanText(overview);

    final List<String> sentences =
        _sentences(cleaned);

    if (sentences.isEmpty) {
      return _limit(cleaned, 280);
    }

    String result = '';

    for (final String sentence in sentences) {
      final String next =
          result.isEmpty
              ? sentence
              : '$result $sentence';

      if (next.length > 280) {
        break;
      }

      result = next;

      if (result.length > 180) {
        break;
      }
    }

    if (result.isEmpty) {
      result = sentences.first;
    }

    return _limit(result, 280);
  }

  // ==========================================================
  // SHORT FINDING
  // ==========================================================

  String _shortFinding(String text) {
    final String cleaned =
        _cleanText(text);

    final List<String> items =
        _items(cleaned);

    if (items.isEmpty) {
      return _limit(cleaned, 250);
    }

    String result =
        _removeBullet(items.first);

    return _limit(result, 250);
  }

  // ==========================================================
  // SPLIT SENTENCES
  // ==========================================================

  List<String> _sentences(String text) {
    final List<String> result = [];

    final List<String> parts =
        text.split('.');

    for (String part in parts) {
      part = part.trim();

      if (part.isNotEmpty) {
        result.add('$part.');
      }
    }

    return result;
  }

  // ==========================================================
  // ITEMS
  // ==========================================================

  List<String> _items(String text) {
    if (text.trim().isEmpty) {
      return [];
    }

    final List<String> lines =
        text.split('\n');

    final List<String> result = [];

    for (String line in lines) {
      line = _removeBullet(line.trim());

      if (line.isNotEmpty) {
        result.add(line);
      }
    }

    if (result.length > 1) {
      return result;
    }

    if (text.contains(';')) {
      return text
          .split(';')
          .map(
            (item) =>
                _removeBullet(item.trim()),
          )
          .where(
            (item) => item.isNotEmpty,
          )
          .toList();
    }

    return result;
  }

  // ==========================================================
  // LIMIT TEXT
  // ==========================================================

  String _limit(
    String text,
    int maxLength,
  ) {
    if (text.length <= maxLength) {
      return text;
    }

    return '${text.substring(0, maxLength - 3)}...';
  }

  // ==========================================================
  // CONFIDENCE
  // ==========================================================

  
}