---
name: api-integration
description: Integrates new backend API endpoints into the app. Use when adding new API calls, connecting screens to real data, or replacing mock data with API responses.
---

# API Integration Skill

Guides the process of integrating new backend API endpoints into the Flutter app following established patterns.

## When to use this skill

- User provides a new API endpoint to integrate
- User wants to replace mock/placeholder data with real API data
- User asks to "connect to the backend" or "add an API call"
- User shares API response JSON and wants it wired into the UI

## Server & Authentication

- **Base URL**: Defined in `lib/core/network/api_constants.dart` as `ApiConstants.baseUrl`
- **Auth**: Bearer token, obtained from login and passed via `ModalRoute.of(context)?.settings.arguments` as `AppUser`
- **HTTP package**: `package:http/http.dart` (already in pubspec.yaml)

## Integration Checklist

### Step 1: Register the endpoint

Add the new path to `lib/core/network/api_constants.dart`:

```dart
class ApiConstants {
  static const String baseUrl = 'http://62.84.179.155:8080';
  
  // Existing
  static const String loginPath = '/auth/login';
  static const String usersPath = '/users';
  
  // NEW — add your endpoint here
  static const String newEndpointPath = '/your/endpoint';
}
```

### Step 2: Create or update the data service

Place in the relevant feature's `data/` folder:

```dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../../core/network/api_constants.dart';

class <Feature>ApiService {
  /// GET request pattern
  static Future<List<ModelClass>> fetchItems({
    required String token,
    int limit = 50,
    int page = 1,
  }) async {
    final response = await http.get(
      Uri.parse('${ApiConstants.baseUrl}${ApiConstants.endpointPath}?limit=$limit&page=$page'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body);
      return data.map((e) => ModelClass.fromJson(e as Map<String, dynamic>)).toList();
    }

    throw Exception('Failed to load data (${response.statusCode})');
  }

  /// POST request pattern
  static Future<bool> createItem({
    required String token,
    required Map<String, dynamic> body,
  }) async {
    final response = await http.post(
      Uri.parse('${ApiConstants.baseUrl}${ApiConstants.endpointPath}'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(body),
    );

    return response.statusCode == 200 || response.statusCode == 201;
  }
}
```

### Step 3: Create the data model

```dart
class ModelClass {
  final String id;
  final String name;
  // ...fields from API response

  const ModelClass({required this.id, required this.name});

  factory ModelClass.fromJson(Map<String, dynamic> json) {
    return ModelClass(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
    );
  }
}
```

**Key rules for models:**
- Use `as Type? ?? defaultValue` for null safety
- Map API integer codes to enums (e.g., `intLevel`: 0=Admin, 1=SafetyOfficer, 2=Worker)
- Add Arabic helper getters (e.g., `roleArabic`, `statusArabic`)

### Step 4: Wire into the screen

In the screen's state class:

```dart
List<ModelClass> _items = [];
bool _isLoading = true;
String? _errorMessage;
AppUser? _currentUser;

@override
void didChangeDependencies() {
  super.didChangeDependencies();
  if (_currentUser == null) {
    _currentUser = ModalRoute.of(context)?.settings.arguments as AppUser?;
    _fetchData();
  }
}

Future<void> _fetchData() async {
  setState(() { _isLoading = true; _errorMessage = null; });
  
  try {
    final token = _currentUser?.token ?? '';
    final items = await FeatureApiService.fetchItems(token: token);
    if (!mounted) return;
    setState(() { _items = items; _isLoading = false; });
  } catch (e) {
    if (!mounted) return;
    setState(() {
      _errorMessage = 'خطأ في الاتصال. تأكد من اتصالك بالإنترنت.';
      _isLoading = false;
    });
  }
}
```

### Step 5: Handle loading/error/empty states

Always implement these 3 UI states:

1. **Loading**: `CircularProgressIndicator(color: Color(0xFF005EA4))`
2. **Error**: Error icon + Arabic message + "إعادة المحاولة" retry button
3. **Empty**: Relevant icon + "لا يوجد بيانات" message

### Step 6: Clean up

- **Delete any mock data** files or inline mock lists that the API replaces
- Remove unused imports
- Run `flutter analyze` to verify

## Common API Role Mappings

| API `intLevel` | Role | Arabic |
|---|---|---|
| 0 | Admin | مدير |
| 1 | SafetyOfficer | مسؤول سلامة |
| 2 | Worker | عامل |
