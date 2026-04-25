import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/glass_card.dart';
import 'passport_view_screen.dart';

class RegisterPetScreen extends StatefulWidget {
  const RegisterPetScreen({super.key});

  @override
  State<RegisterPetScreen> createState() => _RegisterPetScreenState();
}

class _RegisterPetScreenState extends State<RegisterPetScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _breedCtrl = TextEditingController();
  final _ageCtrl = TextEditingController();

  String _selectedSpecies = 'dog';
  String? _selectedBreed;
  bool _isLoading = false;
  bool _isOtherBreed = false;

  final Map<String, List<String>> _breedsMap = {
    'dog': [
      'Golden Retriever',
      'German Shepherd',
      'Labrador Retriever',
      'Poodle',
      'French Bulldog',
      'Beagle',
      'Rottweiler',
      'Yorkshire Terrier',
      'Dachshund',
      'Boxer',
      'Siberian Husky',
      'Other',
    ],
    'cat': [
      'Persian',
      'Siamese',
      'Maine Coon',
      'Bengal',
      'Ragdoll',
      'British Shorthair',
      'Sphynx',
      'Abyssinian',
      'American Shorthair',
      'Scottish Fold',
      'Russian Blue',
      'Other',
    ],
  };

  final List<Map<String, TextEditingController>> _vaccines = [];

  void _addVaccine() {
    setState(() {
      _vaccines.add({
        'name': TextEditingController(),
        'date': TextEditingController(),
        'next': TextEditingController(),
        'by': TextEditingController(),
      });
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isLoading = true;
    });

    final breed = _isOtherBreed ? _breedCtrl.text : _selectedBreed;

    final vaccines = _vaccines.map((v) {
      final m = <String, dynamic>{'vaccine_name': v['name']!.text};
      if (v['date']!.text.isNotEmpty) m['date_administered'] = v['date']!.text;
      if (v['next']!.text.isNotEmpty) m['next_due_date'] = v['next']!.text;
      if (v['by']!.text.isNotEmpty) m['administered_by'] = v['by']!.text;
      return m;
    }).toList();

    try {
      final pet = await ApiService.registerPet({
        'name': _nameCtrl.text,
        'species': _selectedSpecies,
        'breed': breed == null || breed.isEmpty ? null : breed,
        'age': double.tryParse(_ageCtrl.text),
        'vaccines': vaccines,
      });

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => PassportViewScreen(petData: pet),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF0D0D1A), Color(0xFF1A1035)],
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
                  child: Form(
                    key: _formKey,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _sectionLabel('Pet Information'),
                          const SizedBox(height: 16),
                          _buildSpeciesToggle(),
                          const SizedBox(height: 16),
                          _buildField(_nameCtrl, 'Pet Name *', Icons.pets),
                          _buildBreedDropdown(),
                          if (_isOtherBreed)
                            _buildField(_breedCtrl, 'Specify Breed *', Icons.category_outlined),
                          _buildField(_ageCtrl, 'Age (years)',
                              Icons.cake_outlined,
                              inputType: TextInputType.number),
                          const SizedBox(height: 24),
                          _buildVaccinesSection(),
                          const SizedBox(height: 32),
                          _buildSubmitButton(),
                        ],
                      ),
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
          const Text('Register Pet',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _sectionLabel(String label) {
    return Text(label.toUpperCase(),
        style: const TextStyle(
            color: Color(0xFF6C63FF),
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 2));
  }

  Widget _buildSpeciesToggle() {
    return GlassCard(
      padding: const EdgeInsets.all(6),
      child: Row(
        children: ['dog', 'cat'].map((s) {
          final selected = _selectedSpecies == s;
          return Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _selectedSpecies = s;
                  _selectedBreed = null;
                  _isOtherBreed = false;
                  _breedCtrl.clear();
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: selected
                      ? const Color(0xFF6C63FF)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  s == 'dog' ? '🐕 Dog' : '🐈 Cat',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: selected ? Colors.white : Colors.white54,
                      fontWeight: FontWeight.w600),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildBreedDropdown() {
    final breeds = _breedsMap[_selectedSpecies]!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: DropdownButtonFormField<String>(
          initialValue: _selectedBreed,
          dropdownColor: const Color(0xFF1A1A2E),
          icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFF6C63FF)),
          style: const TextStyle(color: Colors.white, fontSize: 16),
          decoration: const InputDecoration(
            icon: Icon(Icons.category_outlined, color: Color(0xFF6C63FF), size: 20),
            labelText: 'Select Breed',
            labelStyle: TextStyle(color: Colors.white54),
            border: InputBorder.none,
          ),
          items: breeds.map((b) => DropdownMenuItem(
            value: b,
            child: Text(b),
          )).toList(),
          onChanged: (val) {
            setState(() {
              _selectedBreed = val;
              _isOtherBreed = (val == 'Other');
            });
          },
        ),
      ),
    );
  }

  Widget _buildField(TextEditingController ctrl, String label, IconData icon,
      {TextInputType inputType = TextInputType.text}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: TextFormField(
          controller: ctrl,
          keyboardType: inputType,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            icon: Icon(icon, color: const Color(0xFF6C63FF), size: 20),
            labelText: label,
            labelStyle: const TextStyle(color: Colors.white54),
            border: InputBorder.none,
          ),
          validator: (v) =>
              label.endsWith('*') && (v == null || v.isEmpty) ? 'Required' : null,
        ),
      ),
    );
  }

  Widget _buildVaccinesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _sectionLabel('Vaccines'),
            TextButton.icon(
              onPressed: _addVaccine,
              icon: const Icon(Icons.add, color: Color(0xFF6C63FF), size: 18),
              label: const Text('Add',
                  style: TextStyle(color: Color(0xFF6C63FF))),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ..._vaccines.asMap().entries.map((entry) {
          final i = entry.key;
          final v = entry.value;
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: GlassCard(
              tint: const Color(0x156C63FF),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Vaccine ${i + 1}',
                          style: const TextStyle(
                              color: Colors.white70,
                              fontWeight: FontWeight.w600)),
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            _vaccines.removeAt(i);
                          });
                        },
                        child: const Icon(Icons.close,
                            color: Colors.white38, size: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _miniField(v['name']!, 'Vaccine Name *'),
                  _miniField(v['date']!, 'Date Administered (YYYY-MM-DD)'),
                  _miniField(v['next']!, 'Next Due (YYYY-MM-DD)'),
                  _miniField(v['by']!, 'Administered By'),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _miniField(TextEditingController ctrl, String hint) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextFormField(
        controller: ctrl,
        style: const TextStyle(color: Colors.white, fontSize: 13),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Colors.white12),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Colors.white12),
          ),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
      ),
    );
  }

  Widget _buildSubmitButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: _isLoading ? null : _submit,
        icon: _isLoading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white))
            : const Icon(Icons.qr_code_2_rounded),
        label: const Text('Generate Passport & QR Code',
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
