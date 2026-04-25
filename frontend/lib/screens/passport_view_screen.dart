import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../widgets/glass_card.dart';
import 'scan_screen.dart';

class PassportViewScreen extends StatelessWidget {
  final Map<String, dynamic> petData;

  const PassportViewScreen({super.key, required this.petData});

  @override
  Widget build(BuildContext context) {
    final profileUrl = petData['profile_url'] as String? ?? '';
    final vaccines = (petData['vaccines'] as List?) ?? [];

    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF0D0D1A), Color(0xFF1A0A2E)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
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
                      const Text('Digital Passport',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        GlassCard(
                          tint: const Color(0x1A6C63FF),
                          child: Column(
                            children: [
                              _passportHeader(),
                              const SizedBox(height: 20),
                              _petAvatar(),
                              const SizedBox(height: 16),
                              _petName(),
                              const SizedBox(height: 24),
                              _petDetails(),
                              const SizedBox(height: 20),
                              _passportUUID(),
                              const Divider(color: Colors.white12, height: 32),
                              _qrSection(profileUrl),
                            ],
                          ),
                        ),
                        if (vaccines.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          _vaccineHistory(vaccines),
                        ],
                        const SizedBox(height: 20),
                        _scanButton(context),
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

  Widget _passportHeader() {
    final species = petData['species'] as String? ?? 'dog';
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF6C63FF), Color(0xFF8B8BFF)],
            ),
            borderRadius: BorderRadius.circular(30),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF6C63FF).withValues(alpha: 0.3),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Text('OFFICIAL PASSPORT',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2.0)),
        ),
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: Text(species == 'dog' ? '🐕' : '🐈',
              style: const TextStyle(fontSize: 22)),
        ),
      ],
    );
  }

  Widget _petAvatar() {
    final species = petData['species'] as String? ?? 'dog';
    return Container(
      width: 80,
      height: 80,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          colors: [Color(0xFF6C63FF), Color(0xFFFF6B9D)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6C63FF).withValues(alpha: 0.4),
            blurRadius: 20,
          )
        ],
      ),
      child: Center(
        child: Text(species == 'dog' ? '🐕' : '🐈',
            style: const TextStyle(fontSize: 40)),
      ),
    );
  }

  Widget _petName() {
    return Column(
      children: [
        Text(petData['name'] as String? ?? '',
            style: const TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Text(
          '${petData['breed'] ?? 'Unknown Breed'} · ${petData['age'] != null ? "${petData['age']}y" : "Age N/A"}',
          style: const TextStyle(color: Colors.white54, fontSize: 14),
        ),
      ],
    );
  }

  Widget _petDetails() {
    final owner = petData['owner_name'] as String?;
    final species = petData['species'] as String? ?? '';
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _detailChip('Species', species.toUpperCase()),
        if (owner != null && owner.isNotEmpty) _detailChip('Owner', owner),
      ],
    );
  }

  Widget _detailChip(String label, String value) {
    return Column(
      children: [
        Text(label,
            style: const TextStyle(
                color: Colors.white38,
                fontSize: 10,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(value,
            style: const TextStyle(
                color: Colors.white70,
                fontSize: 13,
                fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _passportUUID() {
    final id = petData['id'] as String? ?? '';
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      borderRadius: 12,
      child: Row(
        children: [
          const Icon(Icons.fingerprint_rounded,
              color: Color(0xFF6C63FF), size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(id,
                style: const TextStyle(color: Colors.white54, fontSize: 11),
                overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }

  Widget _qrSection(String url) {
    return Column(
      children: [
        const Text('SECURE QR IDENTIFIER',
            style: TextStyle(
                color: Colors.white24,
                fontSize: 9,
                letterSpacing: 2.0,
                fontWeight: FontWeight.w900)),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.4),
                blurRadius: 30,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: QrImageView(
            data: url.isNotEmpty ? url : 'https://petscan.app',
            version: QrVersions.auto,
            size: 140,
            eyeStyle: const QrEyeStyle(
              eyeShape: QrEyeShape.square,
              color: Colors.black,
            ),
            dataModuleStyle: const QrDataModuleStyle(
              dataModuleShape: QrDataModuleShape.square,
              color: Colors.black,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          url.toUpperCase(),
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.15),
            fontSize: 8,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
        ),
      ],
    );
  }

  Widget _vaccineHistory(List vaccines) {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('VACCINATION HISTORY',
              style: TextStyle(
                  color: Color(0xFF6C63FF),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2)),
          const SizedBox(height: 16),
          ...vaccines.map<Widget>((v) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0x1A4CAF50),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.vaccines_rounded,
                          color: Color(0xFF4CAF50), size: 18),
                    ),
                    const SizedBox(width: 14),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(v['vaccine_name'] as String? ?? '',
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 14)),
                        if (v['date_administered'] != null)
                          Text('Administered: ${v['date_administered']}',
                              style: const TextStyle(
                                  color: Colors.white54, fontSize: 12)),
                      ],
                    ),
                  ],
                ),
              )),
        ],
      ),
    );
  }

  Widget _scanButton(BuildContext context) {
    final species = petData['species'] as String? ?? 'dog';
    final petId = petData['id'] as String?;
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ScanScreen(species: species, petId: petId),
          ),
        ),
        icon: const Icon(Icons.document_scanner_rounded),
        label: const Text('Run Pain Scan',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF6C63FF),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
      ),
    );
  }
}
