---
name: feature-scaffold
description: Scaffolds a new feature module in the Feature-First architecture. Use when the user asks to create a new feature, add a new module, or set up a new screen/page with its data and cubit layers.
---

# Feature Scaffold Skill

Creates a complete feature folder structure following the project's Feature-First architecture conventions.

## When to use this skill

- User asks to "create a new feature" or "add a new module"
- User wants to add a new screen that deserves its own feature folder
- User says "scaffold", "set up", or "create feature for X"

## Architecture Overview

This project uses **Feature-First Architecture** with the following structure:

```
lib/
├── core/                    # Shared across all features
│   ├── models/              # Shared data models (e.g., user_model.dart)
│   ├── network/             # API configuration (api_constants.dart)
│   ├── services/            # Shared service singletons (FCM, notifications, secure storage)
│   ├── utils/               # Constants, colors (app_colors.dart), helpers
│   └── widgets/             # Shared widgets (custom buttons, loaders)
│
├── features/
│   └── <feature_name>/      # One folder per feature
│       ├── data/            # API services, repositories, feature-specific models
│       ├── cubit/           # State management (flutter_bloc cubits)
│       └── presentation/    # Screens and feature-specific widgets
```

## How to scaffold a new feature

### Step 1: Create the folder structure

For a feature named `<feature_name>`, create:

```
lib/features/<feature_name>/
├── data/
│   └── <feature_name>_service.dart
├── cubit/
│   └── <feature_name>_cubit.dart
└── presentation/
    └── <feature_name>_screen.dart
```

### Step 2: Data layer (`data/`)

Create the API service file following this pattern:

```dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../../core/network/api_constants.dart';

class <FeatureName>Service {
  static Future<List<...>> fetchData({required String token}) async {
    final response = await http.get(
      Uri.parse('${ApiConstants.baseUrl}/<endpoint>'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      // Parse and return data
    }

    throw Exception('Failed to load data (${response.statusCode})');
  }
}
```

**Key rules:**
- Always use `ApiConstants.baseUrl` — never hardcode URLs
- Add new endpoint paths to `core/network/api_constants.dart`
- Use Bearer token authentication from the logged-in user
- Feature-specific models live in the feature's `data/` folder
- Shared models (like `AppUser`) live in `core/models/`

### Step 3: Cubit layer (`cubit/`)

Create a placeholder cubit file:

```dart
// <FeatureName> Cubit — placeholder for state management.
// Implement with flutter_bloc when ready.
```

### Step 4: Presentation layer (`presentation/`)

Create screens following the project's RTL Arabic design system:

```dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/models/user_model.dart';

class <FeatureName>Screen extends StatefulWidget {
  const <FeatureName>Screen({super.key});

  @override
  State<<FeatureName>Screen> createState() => _<FeatureName>ScreenState();
}
```

**Key rules:**
- Wrap with `Directionality(textDirection: TextDirection.rtl, ...)`
- Use `GoogleFonts.notoKufiArabic()` for headlines
- Use `GoogleFonts.cairo()` for body text
- Use colors from `core/utils/app_colors.dart`
- Background: `Color(0xFFF7F9FB)`
- **Naming**: top-level routed screens use `<feature>_screen.dart`; embedded
  tab-content widgets (not directly navigated to) use `<feature>_view.dart`.

### Step 5: Wire up

- Add routes in `main.dart` if the feature has navigable screens
- Import from the new feature path, never from old `screens/` or `services/`

## Decision Tree

```
Is this a completely new domain (e.g., inspections, reports)?
  → Create a new feature folder under features/

Is this extending an existing feature (e.g., adding edit to user_management)?
  → Add files to the existing feature folder

Is this a shared utility (e.g., date formatter, custom button)?
  → Add to core/utils/ or core/widgets/
```
