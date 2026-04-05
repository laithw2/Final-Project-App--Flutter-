---
name: flutter-quality
description: Runs Flutter analysis, fixes lint issues, and validates the project builds correctly. Use when checking code quality, fixing warnings, or verifying the app compiles after changes.
---

# Flutter Quality Skill

Validates code quality and ensures the project compiles after changes.

## When to use this skill

- After creating new files or moving files (refactoring)
- After adding new dependencies to `pubspec.yaml`
- When the user asks to "check", "analyze", "fix lint", or "verify"
- Before declaring any task as complete

## Quality Checklist

### Step 1: Resolve dependencies

```bash
flutter pub get
```

Run this whenever `pubspec.yaml` changes or new packages are added.

### Step 2: Static analysis

```bash
flutter analyze
```

Fix any issues found. Common fixes:
- Unused imports → remove them
- Missing imports → add them using feature-first paths
- Deprecated API → use the suggested replacement

### Step 3: Import path conventions

**Correct** (feature-first relative paths):
```dart
import '../../../core/models/user_model.dart';
import '../../user_management/data/user_api_service.dart';
import '../data/auth_service.dart';
```

**Incorrect** (old layer-first paths — these directories no longer exist):
```dart
import '../models/user_model.dart';       // ❌ OLD
import '../services/auth_service.dart';   // ❌ OLD
import '../screens/admin_home_screen.dart'; // ❌ OLD
```

### Step 4: Verify the build

```bash
flutter build apk --debug
```

Only run this if `flutter analyze` passes cleanly.

## Current Dependencies

From `pubspec.yaml`:
- `http: ^1.2.2` — HTTP networking
- `google_fonts: ^6.2.1` — Typography
- `image_picker: ^1.1.2` — Camera/gallery image selection

## Common Fix Patterns

### Missing 'dart:convert'
If using `jsonEncode` / `jsonDecode`:
```dart
import 'dart:convert';
```

### Missing 'dart:io'
If using `File` (e.g., for image picking):
```dart
import 'dart:io';
```

### Unused variable warning
Prefix with underscore or remove:
```dart
final _unused = value; // suppress warning
```
