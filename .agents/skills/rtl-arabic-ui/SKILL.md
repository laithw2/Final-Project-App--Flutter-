---
name: rtl-arabic-ui
description: Builds Arabic RTL user interfaces following the Salamtak design system. Use when creating or editing screens, forms, cards, or any UI component that needs Arabic text and right-to-left layout.
---

# RTL Arabic UI Skill

Guides the creation of Arabic right-to-left user interfaces using the Salamtak "Atmospheric Precision" design system.

## When to use this skill

- User asks to create a new screen or page
- User wants to convert a screen to Arabic / RTL
- User asks to build a form, card, list, or any UI component
- User mentions "Arabic design", "RTL", or "تصميم عربي"

## Design System: Atmospheric Precision

### Typography

| Usage | Font | Example |
|---|---|---|
| Headlines, titles, nav labels | `GoogleFonts.notoKufiArabic()` | Section headers, app title |
| Body text, labels, hints, buttons | `GoogleFonts.cairo()` | Form labels, descriptions, button text |
| English-only text (rare) | `GoogleFonts.manrope()` or `GoogleFonts.inter()` | Technical labels |

### Color Palette

Reference: `lib/core/utils/app_colors.dart`

| Token | Hex | Usage |
|---|---|---|
| Primary | `#005EA4` | Buttons, active states, links |
| Primary Light | `#0077CE` | Gradient end color |
| Primary Surface | `#D3E4FF` | Icon backgrounds, selected states |
| Background | `#F7F9FB` | Scaffold background |
| Text Primary | `#191C1E` | Main text |
| Text Secondary | `#41474F` | Form labels |
| Text Tertiary | `#48626E` | Subtitles, descriptions |
| Text Muted | `#717880` | Hints, icons, secondary info |
| Border | `#C0C7D0` | Input borders, dividers |
| Surface Dim | `#F2F4F6` | Input fill color |
| Error | `#BA1A1A` | Validation errors |
| Amber | `#7F5300` | Admin role badges |
| Amber Surface | `#FFDDB3` | Admin icon backgrounds |

### Shapes

| Element | Radius |
|---|---|
| Cards | `16px` |
| Input fields | `12px` |
| Buttons (pill) | `26px` |
| Buttons (rect) | `14px` |
| Badges/chips | `20px` |
| Bottom sheet | `20px` (top only) |
| Icon containers | `10-12px` |

## RTL Implementation Patterns

### Screen wrapper

Every screen MUST be wrapped in `Directionality`:

```dart
@override
Widget build(BuildContext context) {
  return Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      backgroundColor: const Color(0xFFF7F9FB),
      // ...
    ),
  );
}
```

### Text fields

```dart
TextFormField(
  textDirection: TextDirection.rtl,
  textAlign: TextAlign.right,
  style: GoogleFonts.cairo(
    fontSize: 15,
    fontWeight: FontWeight.w500,
    color: const Color(0xFF191C1E),
  ),
  decoration: InputDecoration(
    hintText: 'النص التوضيحي...',
    hintTextDirection: TextDirection.rtl,
    hintStyle: GoogleFonts.cairo(
      fontSize: 14,
      fontWeight: FontWeight.w400,
      color: const Color(0xFF717880),
    ),
    prefixIcon: Icon(Icons.icon_name, color: const Color(0xFF717880), size: 20),
    filled: true,
    fillColor: const Color(0xFFF2F4F6),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide.none,
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFF005EA4), width: 2),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFFBA1A1A), width: 1.5),
    ),
    errorStyle: GoogleFonts.cairo(
      fontSize: 12,
      fontWeight: FontWeight.w500,
      color: const Color(0xFFBA1A1A),
    ),
  ),
)
```

**Note**: In RTL mode, `prefixIcon` appears on the **right** (leading side).

### Gradient button

```dart
SizedBox(
  width: double.infinity,
  height: 52,
  child: DecoratedBox(
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF005EA4), Color(0xFF0077CE)],
      ),
      borderRadius: BorderRadius.circular(26),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF005EA4).withValues(alpha: 0.3),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: ElevatedButton(
      onPressed: () {},
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.transparent,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
        ),
      ),
      child: Text(
        'نص الزر',
        style: GoogleFonts.cairo(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    ),
  ),
)
```

### Card container

```dart
Container(
  width: double.infinity,
  padding: const EdgeInsets.all(20),
  decoration: BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    boxShadow: [
      BoxShadow(
        color: const Color(0xFF191C1E).withValues(alpha: 0.06),
        blurRadius: 24,
        offset: const Offset(0, 8),
      ),
    ],
  ),
  child: Column(children: [...]),
)
```

### Section header

```dart
Row(
  children: [
    Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFFD3E4FF),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(Icons.icon_name, size: 18, color: const Color(0xFF005EA4)),
    ),
    const SizedBox(width: 10),
    Text(
      'عنوان القسم',
      style: GoogleFonts.notoKufiArabic(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: const Color(0xFF191C1E),
      ),
    ),
  ],
)
```

### SnackBar (success/error)

```dart
ScaffoldMessenger.of(context).showSnackBar(
  SnackBar(
    content: Text(
      'رسالة النجاح أو الخطأ',
      style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
      textDirection: TextDirection.rtl,
    ),
    backgroundColor: const Color(0xFF005EA4), // or 0xFFBA1A1A for error
    behavior: SnackBarBehavior.floating,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    margin: const EdgeInsets.all(16),
  ),
);
```

### Bottom sheet

```dart
showModalBottomSheet(
  context: context,
  backgroundColor: Colors.white,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
  ),
  builder: (ctx) => Directionality(
    textDirection: TextDirection.rtl,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Container(
            width: 36, height: 4,
            decoration: BoxDecoration(
              color: const Color(0xFFC0C7D0),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 20),
          // Content...
        ],
      ),
    ),
  ),
);
```

## Common Arabic Labels

| English | Arabic |
|---|---|
| Users | المستخدمون |
| Add User | إضافة مستخدم |
| Search | البحث |
| Filter | تصفية |
| Role | الدور |
| Admin | مدير |
| Safety Officer | مسؤول سلامة |
| Worker | عامل |
| Active | نشط |
| Inactive | غير نشط |
| Save | حفظ |
| Cancel | إلغاء |
| Retry | إعادة المحاولة |
| Login | تسجيل الدخول |
| Logout | تسجيل الخروج |
| Password | كلمة المرور |
| Username | اسم المستخدم |
| Full Name | الاسم الكامل |
| Phone | رقم الهاتف |
| Profile | الملف الشخصي |
| Settings | الإعدادات |
| Error connecting | خطأ في الاتصال |
| No data | لا يوجد بيانات |
