import 'package:flutter/material.dart';
import '../widgets/glass_card.dart';
import '../services/api_service.dart';
import 'login_screen.dart';
import 'account_action_screen.dart';
import 'settings_screen.dart';
import 'help_support_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late TextEditingController _nameCtrl;
  bool _isEditing = false;

  @override
  void initState() {
    super.initState();
    final user = ApiService.user;
    _nameCtrl = TextEditingController(text: user?['full_name'] ?? '');
  }

  void _handleLogout() {
    ApiService.setToken('');
    ApiService.setUser({});
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const PetScanLoginPage()),
      (route) => false,
    );
  }

  void _showInfo(String title, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFF6C63FF),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _navigateToContent({
    required String title,
    required IconData icon,
    required String content,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AccountActionScreen(
          title: title,
          icon: icon,
          content: content,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ApiService.user;
    final email = user?['email'] ?? 'Not Logged In';

    return Scaffold(
      body: Stack(
        children: [
          // Background - Premium Pets
          Positioned.fill(
            child: Image.asset(
              'assets/images/dashboard/passport_bg_v2.png',
              fit: BoxFit.cover,
            ),
          ),
          Positioned.fill(
              child: Container(color: Colors.black.withValues(alpha: 0.6))),
          
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
                children: [
                  // Custom Header
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
                        onPressed: () => Navigator.pop(context),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'MY PROFILE',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 40),
                  
                  // User Core Info
                  _buildProfileHeader(email),
                  const SizedBox(height: 32),
                  
                  // Menu Items
                  _buildMenuSection(),
                  
                  const SizedBox(height: 48),
                  
                  // Logout Button
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: OutlinedButton.icon(
                      onPressed: _handleLogout,
                      icon: const Icon(Icons.logout_rounded, color: Colors.redAccent),
                      label: const Text('LOGOUT SECURELY', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Colors.redAccent.withValues(alpha: 0.3)),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        backgroundColor: Colors.redAccent.withValues(alpha: 0.05),
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileHeader(String email) {
    return GlassCard(
      borderRadius: 32,
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Stack(
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF6C63FF), width: 2),
                ),
                child: CircleAvatar(
                  radius: 50,
                  backgroundImage: (ApiService.user?['profile_photo_url'] != null && ApiService.user!['profile_photo_url'].startsWith('http'))
                      ? NetworkImage(ApiService.user!['profile_photo_url']) as ImageProvider
                      : AssetImage(ApiService.user?['profile_photo_url'] ?? 'assets/avatars/avatar_dog_v2.png'),
                ),
              ),
              Positioned(
                bottom: 0,
                right: 0,
                child: GestureDetector(
                  onTap: _showAvatarPicker,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: const BoxDecoration(
                      color: Color(0xFF6C63FF),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.edit_rounded, color: Colors.white, size: 18),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (!_isEditing)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  _nameCtrl.text,
                  style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: const Icon(Icons.edit_rounded, color: Colors.white38, size: 18),
                  onPressed: () => setState(() => _isEditing = true),
                ),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _nameCtrl,
                    autofocus: true,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      hintText: 'Enter your name',
                      hintStyle: TextStyle(color: Colors.white24),
                      border: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF6C63FF))),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.check_circle_rounded, color: Colors.greenAccent),
                  onPressed: () => setState(() {
                    _isEditing = false;
                    _showInfo('Success', 'Profile name updated!');
                  }),
                ),
              ],
            ),
          Text(
            email,
            style: const TextStyle(color: Colors.white38, fontSize: 14),
          ),
        ],
      ),
    );
  }

  void _showAvatarPicker() {
    final List<String> avatars = [
      'assets/avatars/avatar_dog_v2.png',
      'assets/avatars/avatar_cat_v2.png',
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => GlassCard(
        borderRadius: 32,
        padding: const EdgeInsets.all(24),
        tint: const Color(0xFF1A1A2E).withValues(alpha: 0.9),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'SELECT AVATAR',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w900,
                letterSpacing: 2.0,
              ),
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 16,
              runSpacing: 16,
              alignment: WrapAlignment.center,
              children: avatars.map((path) => GestureDetector(
                onTap: () async {
                  Navigator.pop(context);
                  await ApiService.updateAvatar(path);
                  setState(() {});
                  _showInfo('Success', 'Avatar updated!');
                },
                child: CircleAvatar(
                  radius: 35,
                  backgroundColor: const Color(0xFF0D0D1A),
                  backgroundImage: AssetImage(path),
                ),
              )).toList(),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuSection() {
    return Column(
      children: [
        _menuCard(
          title: 'Account Settings',
          icon: Icons.settings_rounded,
          subtitle: 'Security, Email, Notifications',
          onTap: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
            setState(() {}); // Refresh if photo changed
          },
        ),
        const SizedBox(height: 16),
        _menuCard(
          title: 'Help & Support',
          icon: Icons.help_center_rounded,
          subtitle: 'FAQs, WhatsApp, Support',
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HelpSupportScreen())),
        ),
        const SizedBox(height: 16),
        _menuCard(
          title: 'Privacy Policy',
          icon: Icons.privacy_tip_rounded,
          subtitle: 'Data usage, terms and conditions',
          onTap: () => _navigateToContent(
            title: 'Privacy Policy',
            icon: Icons.privacy_tip_rounded,
            content: "Your privacy is our priority at PetScan AI. All diagnostic data is stored securely and never shared with advertisers. We use advanced, enterprise-grade privacy protocols for all image analysis, ensuring your pet's photos are never used for training other models. You have full control over your diagnostic history and account data.",
          ),
        ),
        const SizedBox(height: 16),
        _menuCard(
          title: 'About PetScan AI',
          icon: Icons.info_rounded,
          subtitle: 'Version 1.0.2 - Premium MVP',
          onTap: () => _navigateToContent(
            title: 'About PetScan AI',
            icon: Icons.info_rounded,
            content: "PetScan AI was founded with a single mission: to provide every pet owner with high-fidelity health monitoring at their fingertips. By combining professional veterinary pain management standards with state-of-the-art artificial intelligence, we empower you to detect early signs of discomfort in your dogs and cats. I'm Abdul Rehman, and I'm dedicated to making pet care more accessible and scientific for everyone.",
          ),
        ),
      ],
    );
  }

  Widget _menuCard({
    required String title,
    required IconData icon,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        borderRadius: 24,
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF6C63FF).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, color: const Color(0xFF6C63FF), size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 12),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, color: Colors.white.withValues(alpha: 0.2), size: 16),
          ],
        ),
      ),
    );
  }
}
