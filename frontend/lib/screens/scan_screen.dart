import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';
import '../widgets/glass_card.dart';
import '../constants.dart';
import 'camera_screen.dart';

class ScanScreen extends StatefulWidget {
  final String species;
  final String? petId;

  const ScanScreen({super.key, required this.species, this.petId});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  XFile? _image;
  Uint8List? _imageBytes;  // used for web-compatible rendering
  bool _isAnalyzing = false;
  Map<String, dynamic>? _result;
  String? _error;

  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: source, imageQuality: 90);
    if (picked != null) {
      final bytes = await picked.readAsBytes();
      setState(() {
        _image = picked;
        _imageBytes = bytes;
        _result = null;
        _error = null;
      });
    }
  }

  Future<void> _openCamera() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => const CameraScreen()),
    );
    if (result != null && result['bytes'] != null) {
      setState(() {
        _image = result['file'] as XFile;
        _imageBytes = result['bytes'] as Uint8List;
        _result = null;
        _error = null;
      });
    }
  }

  Future<void> _analyze() async {
    if (_image == null) return;
    setState(() {
      _isAnalyzing = true;
      _error = null;
    });
    try {
      final bytes = await _image!.readAsBytes();
      final filename = _image!.name;
      final result = await ApiService.analyzePain(
        imageBytes: bytes,
        filename: filename,
        species: widget.species,
        petId: widget.petId,
      );
      setState(() {
        _result = result;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
      });
    } finally {
      setState(() {
        _isAnalyzing = false;
      });
    }
  }

  Color get _speciesColor => widget.species == 'dog'
      ? const Color(0xFF4776E6)
      : const Color(0xFFFF6B9D);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFF0D0D1A),
                  _speciesColor.withValues(alpha: 0.15),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                _buildAppBar(context),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        _buildImageSection(),
                        const SizedBox(height: 24),
                        if (_image != null && _result == null && !_isAnalyzing)
                          _buildAnalyzeButton(),
                        if (_isAnalyzing) _buildLoadingCard(),
                        if (_result != null) _buildResultCard(),
                        if (_error != null) _buildErrorCard(),
                        const SizedBox(height: 24),
                        _buildPickButtons(),
                      ],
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

  Widget _buildAppBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: GlassCard(
              padding: const EdgeInsets.all(10),
              borderRadius: 14,
              child: const Icon(Icons.arrow_back_ios_rounded,
                  color: Colors.white, size: 18),
            ),
          ),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${widget.species == "dog" ? "🐕" : "🐈"} ${widget.species[0].toUpperCase()}${widget.species.substring(1)} Pain Scanner',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold),
              ),
              Text('Pro AI Facial Analysis',
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.5),
                      fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildImageSection() {
    return GlassCard(
      padding: const EdgeInsets.all(0),
      borderRadius: 24,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: SizedBox(
          width: double.infinity,
          height: 280,
          child: _imageBytes == null
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_photo_alternate_outlined,
                        color: _speciesColor, size: 60),
                    const SizedBox(height: 16),
                    const Text('Add pet photo to analyze',
                        style:
                            TextStyle(color: Colors.white54, fontSize: 15)),
                  ],
                )
              : Image.memory(_imageBytes!,
                  fit: BoxFit.cover, width: double.infinity),
        ),
      ),
    );
  }

  Widget _buildPickButtons() {
    return Row(
      children: [
        Expanded(
          child: _GlassButton(
            label: 'Camera',
            icon: Icons.camera_alt_rounded,
            color: _speciesColor,
            onTap: _openCamera,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _GlassButton(
            label: 'Gallery',
            icon: Icons.photo_library_rounded,
            color: _speciesColor,
            onTap: () => _pickImage(ImageSource.gallery),
          ),
        ),
      ],
    );
  }

  Widget _buildAnalyzeButton() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: _analyze,
          icon: const Icon(Icons.document_scanner_rounded),
          label: const Text('Analyze with AI',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          style: ElevatedButton.styleFrom(
            backgroundColor: _speciesColor,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18)),
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingCard() {
    return GlassCard(
      child: Column(
        children: [
          CircularProgressIndicator(color: _speciesColor),
          const SizedBox(height: 16),
          const Text('AI analyzing...',
              style: TextStyle(color: Colors.white70, fontSize: 14)),
        ],
      ),
    );
  }

  Widget _buildResultCard() {
    final score = _result!['pain_score'] as int;
    final confidence = _result!['confidence'] as num;
    final findings = _result!['findings'] as String;
    final rec = _result!['recommendation'] as String;
    final color = painScoreColor(score);

    return GlassCard(
      tint: color.withValues(alpha: 0.1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.auto_awesome_rounded, color: color, size: 18),
                  const SizedBox(width: 8),
                  const Text('AI NEURAL ANALYSIS',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w900)),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: color.withValues(alpha: 0.3)),
                ),
                child: Text(
                  'COMPLETED',
                  style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
          const Divider(color: Colors.white12, height: 28),
          Row(
            children: [
              _ScoreCircle(score: score, color: color),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      rec.toUpperCase(),
                      style: TextStyle(
                          color: color,
                          fontSize: 24,
                          letterSpacing: -0.5,
                          fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 8),
                    _ConfidenceBar(confidence: confidence.toDouble()),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text('VISUAL BIOMARKERS & FINDINGS',
              style: TextStyle(
                  color: Colors.white24,
                  fontSize: 9,
                  letterSpacing: 1.5,
                  fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          Text(findings,
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 14,
                  height: 1.6,
                  fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  Widget _buildErrorCard() {
    return GlassCard(
      tint: const Color(0x15F44336),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded,
              color: Color(0xFFF44336), size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Text(_error!,
                style: const TextStyle(color: Colors.white70, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

class _GlassButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _GlassButton(
      {required this.label,
      required this.icon,
      required this.color,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: GlassCard(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 10),
            Text(label,
                style: TextStyle(
                    color: color,
                    fontSize: 14,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class _ScoreCircle extends StatelessWidget {
  final int score;
  final Color color;

  const _ScoreCircle({required this.score, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 72,
      height: 72,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: color, width: 3),
        color: color.withValues(alpha: 0.1),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('$score',
              style: TextStyle(
                  color: color, fontSize: 28, fontWeight: FontWeight.bold)),
          Text('/10',
              style: TextStyle(
                  color: color.withValues(alpha: 0.7), fontSize: 11)),
        ],
      ),
    );
  }
}

class _ConfidenceBar extends StatelessWidget {
  final double confidence;

  const _ConfidenceBar({required this.confidence});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${confidence.toStringAsFixed(0)}% confidence',
            style: const TextStyle(color: Colors.white54, fontSize: 12)),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: confidence / 100,
            backgroundColor: Colors.white12,
            valueColor:
                const AlwaysStoppedAnimation<Color>(Color(0xFF6C63FF)),
            minHeight: 6,
          ),
        ),
      ],
    );
  }
}
