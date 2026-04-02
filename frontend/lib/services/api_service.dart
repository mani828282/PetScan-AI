import 'dart:convert';
import 'package:http/http.dart' as http;
import '../constants.dart';

class ApiService {
  static const String _base = kBaseUrl;
  static String? _token;
  static Map<String, dynamic>? _user;

  static void setToken(String token) => _token = token;
  static void setUser(Map<String, dynamic> user) => _user = user;
  static String? get token => _token;
  static Map<String, dynamic>? get user => _user;

  // Sign up
  static Future<Map<String, dynamic>> signup(
    String name,
    String email,
    String password,
  ) async {
    final res = await http.post(
      Uri.parse('$_base/signup'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'full_name': name,
        'email': email,
        'password': password,
      }),
    );
    if (res.statusCode == 200) {
      final data = jsonDecode(res.body);
      _token = data['access_token'];
      _user = data['user'];
      return data;
    }
    final error = jsonDecode(res.body);
    throw Exception(error['detail'] ?? 'Signup failed');
  }

  // Login
  static Future<Map<String, dynamic>> login(
    String email,
    String password,
  ) async {
    final res = await http.post(
      Uri.parse('$_base/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );
    if (res.statusCode == 200) {
      final data = jsonDecode(res.body);
      _token = data['access_token'];
      _user = data['user'];
      return data;
    }
    final error = jsonDecode(res.body);
    throw Exception(error['detail'] ?? 'Login failed');
  }

  // Register a new pet
  static Future<Map<String, dynamic>> registerPet(
    Map<String, dynamic> petData,
  ) async {
    final res = await http.post(
      Uri.parse('$_base/register'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $_token',
      },
      body: jsonEncode(petData),
    );
    if (res.statusCode == 200) {
      return jsonDecode(res.body);
    }
    throw Exception('Failed to register pet: ${res.body}');
  }

  // Get full pet profile
  static Future<Map<String, dynamic>> getPet(String petId) async {
    final res = await http.get(Uri.parse('$_base/pet/$petId'));
    if (res.statusCode == 200) {
      return jsonDecode(res.body);
    }
    throw Exception('Pet not found');
  }

  // List all pets (optionally filtered by species)
  static Future<List<dynamic>> listPets({String? species}) async {
    final uri = Uri.parse(
      '$_base/pets',
    ).replace(queryParameters: species != null ? {'species': species} : null);
    final res = await http.get(uri);
    if (res.statusCode == 200) {
      return jsonDecode(res.body) as List;
    }
    throw Exception('Failed to fetch pets');
  }

  // Analyze image for pain
  static Future<Map<String, dynamic>> analyzePain({
    required List<int> imageBytes,
    required String filename,
    required String species,
    String? petId,
  }) async {
    var request = http.MultipartRequest('POST', Uri.parse('$_base/analyze'));
    request.fields['species'] = species;
    if (petId != null) request.fields['pet_id'] = petId;
    request.files.add(
      http.MultipartFile.fromBytes('file', imageBytes, filename: filename),
    );
    final streamed = await request.send();
    final res = await http.Response.fromStream(streamed);
    if (res.statusCode == 200) {
      return jsonDecode(res.body);
    }
    throw Exception('Analysis failed: ${res.body}');
  }

  // Get scan history for a pet
  static Future<List<dynamic>> getPetScans(String petId) async {
    final res = await http.get(Uri.parse('$_base/pet/$petId/scans'));
    if (res.statusCode == 200) {
      return jsonDecode(res.body) as List;
    }
    throw Exception('Failed to fetch scans');
  }

  // Update profile name
  static Future<Map<String, dynamic>> updateProfile(String fullName) async {
    final res = await http.patch(
      Uri.parse('$_base/user/me'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $_token',
      },
      body: jsonEncode({'full_name': fullName}),
    );
    if (res.statusCode == 200) {
      final data = jsonDecode(res.body);
      _user = data;
      return data;
    }
    throw Exception(jsonDecode(res.body)['detail'] ?? 'Update failed');
  }

  // Change password
  static Future<void> changePassword(String oldPass, String newPass) async {
    final res = await http.post(
      Uri.parse('$_base/user/me/change-password'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $_token',
      },
      body: jsonEncode({'old_password': oldPass, 'new_password': newPass}),
    );
    if (res.statusCode != 200) {
      throw Exception(
        jsonDecode(res.body)['detail'] ?? 'Password change failed',
      );
    }
  }

  // Update avatar
  static Future<void> updateAvatar(String photoUrl) async {
    final res = await http.post(
      Uri.parse('$_base/user/me/avatar'),
      headers: {'Authorization': 'Bearer $_token'},
      body: {'photo_url': photoUrl},
    );
    if (res.statusCode == 200) {
      if (_user != null) _user!['profile_photo_url'] = photoUrl;
    } else {
      throw Exception(jsonDecode(res.body)['detail'] ?? 'Avatar update failed');
    }
  }
}
