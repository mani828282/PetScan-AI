import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/glass_card.dart';
import 'register_pet_screen.dart';
import 'passport_view_screen.dart';

class PetListScreen extends StatefulWidget {
  const PetListScreen({super.key});

  @override
  State<PetListScreen> createState() => _PetListScreenState();
}

class _PetListScreenState extends State<PetListScreen> {
  String _filter = 'all';
  late Future<List<dynamic>> _petsFuture;

  @override
  void initState() {
    super.initState();
    _loadPets();
  }

  void _loadPets() {
    final species = _filter == 'all' ? null : _filter;
    setState(() {
      _petsFuture = ApiService.listPets(species: species);
    });
  }

  @override
  Widget build(BuildContext context) {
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
                _buildHeader(context),
                _buildFilterRow(),
                Expanded(
                  child: FutureBuilder<List<dynamic>>(
                    future: _petsFuture,
                    builder: (ctx, snap) {
                      if (snap.connectionState == ConnectionState.waiting) {
                        return const Center(
                            child: CircularProgressIndicator(
                                color: Color(0xFF6C63FF)));
                      }
                      if (snap.hasError) {
                        return Center(
                          child: Text('Error: ${snap.error}',
                              style: const TextStyle(color: Colors.white54)),
                        );
                      }
                      final pets = snap.data ?? [];
                      if (pets.isEmpty) {
                        return const Center(
                          child: Text('No pets registered yet.',
                              style: TextStyle(color: Colors.white38)),
                        );
                      }
                      return RefreshIndicator(
                        onRefresh: () async => _loadPets(),
                        child: ListView.builder(
                          padding: const EdgeInsets.all(24),
                          itemCount: pets.length,
                          itemBuilder: (ctx, i) =>
                              _PetTile(pet: pets[i]),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.push(context,
              MaterialPageRoute(builder: (_) => const RegisterPetScreen()));
          _loadPets();
        },
        icon: const Icon(Icons.add),
        label: const Text('Add Pet'),
        backgroundColor: const Color(0xFF6C63FF),
        foregroundColor: Colors.white,
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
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
          const Text('My Pets',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildFilterRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      child: GlassCard(
        padding: const EdgeInsets.all(6),
        child: Row(
          children: ['all', 'dog', 'cat'].map((s) {
            final selected = _filter == s;
            final label =
                s == 'all' ? 'All 🐾' : s == 'dog' ? '🐕 Dogs' : '🐈 Cats';
            return Expanded(
              child: GestureDetector(
                onTap: () {
                  setState(() => _filter = s);
                  _loadPets();
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: selected
                        ? const Color(0xFF6C63FF)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: selected ? Colors.white : Colors.white54,
                          fontSize: 13,
                          fontWeight: FontWeight.w600)),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _PetTile extends StatelessWidget {
  final Map<String, dynamic> pet;

  const _PetTile({required this.pet});

  @override
  Widget build(BuildContext context) {
    final species = pet['species'] as String? ?? 'dog';
    final name = pet['name'] as String? ?? 'Unknown';
    final breed = pet['breed'] as String?;
    final age = pet['age'];
    final id = pet['id'] as String? ?? '';

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: GestureDetector(
        onTap: () async {
          try {
            final full = await ApiService.getPet(id);
            if (!context.mounted) return;
            Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => PassportViewScreen(petData: full)),
            );
          } catch (e) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text('Error: $e'), backgroundColor: Colors.red));
          }
        },
        child: GlassCard(
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF6C63FF), Color(0xFFFF6B9D)],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Center(
                  child: Text(species == 'dog' ? '🐕' : '🐈',
                      style: const TextStyle(fontSize: 26)),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold)),
                    Text(
                      [
                        if (breed != null) breed,
                        if (age != null) '${age}y',
                        species[0].toUpperCase() + species.substring(1),
                      ].join(' · '),
                      style: const TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded,
                  color: Colors.white38, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}
