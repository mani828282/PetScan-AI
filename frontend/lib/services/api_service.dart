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

  /// Safely decode the response body. If it's not valid JSON (e.g., HTML error
  /// page from Heroku), return a helpful error string instead of crashing.
  static Map<String, dynamic> _safeDecodeMap(http.Response res) {
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) return decoded;
      return {'detail': decoded.toString()};
    } catch (_) {
      // Server returned HTML or empty body
      return {'detail': 'Server error (${res.statusCode}). Please try again.'};
    }
  }

  static String _extractError(http.Response res, String fallback) {
    final body = _safeDecodeMap(res);
    String message = body['detail']?.toString() ?? fallback;

    // Safety Filter: Mask sensitive keywords/patterns if they somehow leak
    final sensitivePatterns = [
      'heroku',
      'sqlite',
      'database',
      'sql',
      '/',
      '\\',
      'http',
      '.py',
      '.dart',
    ];

    bool isSensitive = false;
    final lowerMessage = message.toLowerCase();
    for (final pattern in sensitivePatterns) {
      if (lowerMessage.contains(pattern)) {
        isSensitive = true;
        break;
      }
    }

    if (isSensitive && res.statusCode >= 500) {
      return 'A server error occurred. Please try again later.';
    }

    return message;
  }

  static void _handleNetworkError(dynamic e) {
    final errorString = e.toString().toLowerCase();
    
    // Catch specific network errors like ClientException in flutter web or ConnectionRefused
    if (errorString.contains('clientexception') || 
        errorString.contains('failed host lookup') ||
        errorString.contains('connection refused') ||
        errorString.contains('network') ||
        errorString.contains('xmlhttprequest error') ||
        errorString.contains('socketexception') ||
        (e is Exception && !e.toString().contains('Exception: '))) {
      throw Exception('Connection failed. Please check your internet or server status.');
    }
    
    // For specifically thrown exceptions from our own code, strip out the "Exception:" prefix natively if possible
    // but the fallback in screens will do it anyway.
    throw e;
  }

  // Sign up
  static Future<Map<String, dynamic>> signup(
    String name,
    String email,
    String password,
  ) async {
    try {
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
      throw Exception(_extractError(res, 'Signup failed'));
    } catch (e) {
      _handleNetworkError(e);
      return {};
    }
  }

  // Login
  static Future<Map<String, dynamic>> login(
    String email,
    String password,
  ) async {
    try {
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
      throw Exception(_extractError(res, 'Login failed'));
    } catch (e) {
      _handleNetworkError(e);
      return {};
    }
  }

  // Register a new pet
  static Future<Map<String, dynamic>> registerPet(
    Map<String, dynamic> petData,
  ) async {
    try {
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
      throw Exception(_extractError(res, 'Failed to register pet'));
    } catch (e) {
      _handleNetworkError(e);
      return {};
    }
  }

  // Get full pet profile
  static Future<Map<String, dynamic>> getPet(String petId) async {
    try {
      final res = await http.get(
        Uri.parse('$_base/pet/$petId'),
        headers: {'Authorization': 'Bearer $_token'},
      );
      if (res.statusCode == 200) {
        return jsonDecode(res.body);
      }
      throw Exception(_extractError(res, 'Pet not found'));
    } catch (e) {
      _handleNetworkError(e);
      return {};
    }
  }

  // List all pets (optionally filtered by species)
  static Future<List<dynamic>> listPets({String? species}) async {
    try {
      final uri = Uri.parse('$_base/pets').replace(
        queryParameters: species != null ? {'species': species} : null,
      );
      final res = await http.get(
        uri,
        headers: {'Authorization': 'Bearer $_token'},
      );
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as List;
      }
      throw Exception(_extractError(res, 'Failed to fetch pets'));
    } catch (e) {
      _handleNetworkError(e);
      return [];
    }
  }

  // Analyze image for pain
  static Future<Map<String, dynamic>> analyzePain({
    required List<int> imageBytes,
    required String filename,
    required String species,
    String? petId,
  }) async {
    try {
      var request = http.MultipartRequest('POST', Uri.parse('$_base/analyze'));
      request.headers['Authorization'] = 'Bearer $_token';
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
      throw Exception(_extractError(res, 'Analysis failed'));
    } catch (e) {
      _handleNetworkError(e);
      return {};
    }
  }

  // Get scan history for a pet
  static Future<List<dynamic>> getPetScans(String petId) async {
    try {
      final res = await http.get(
        Uri.parse('$_base/pet/$petId/scans'),
        headers: {'Authorization': 'Bearer $_token'},
      );
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as List;
      }
      throw Exception(_extractError(res, 'Failed to fetch scans'));
    } catch (e) {
      _handleNetworkError(e);
      return [];
    }
  }

  // Update profile name
  static Future<Map<String, dynamic>> updateProfile(String fullName) async {
    try {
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
      throw Exception(_extractError(res, 'Update failed'));
    } catch (e) {
      _handleNetworkError(e);
      return {};
    }
  }

  // Change password
  static Future<void> changePassword(String oldPass, String newPass) async {
    try {
      final res = await http.post(
        Uri.parse('$_base/user/me/change-password'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_token',
        },
        body: jsonEncode({'old_password': oldPass, 'new_password': newPass}),
      );
      if (res.statusCode != 200) {
        throw Exception(_extractError(res, 'Password change failed'));
      }
    } catch (e) {
      _handleNetworkError(e);
    }
  }

  // Update avatar
  static Future<void> updateAvatar(String photoUrl) async {
    try {
      final res = await http.post(
        Uri.parse('$_base/user/me/avatar'),
        headers: {'Authorization': 'Bearer $_token'},
        body: {'photo_url': photoUrl},
      );
      if (res.statusCode == 200) {
        if (_user != null) _user!['profile_photo_url'] = photoUrl;
      } else {
        throw Exception(_extractError(res, 'Avatar update failed'));
      }
    } catch (e) {
      _handleNetworkError(e);
    }
  }
}
