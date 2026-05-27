# 🥗 AI Diet Coach

> **LLM Experiment Project** — Built to explore how Claude API (Anthropic) works in a real mobile app: food photo analysis, meal logging, and personalized diet recommendations.

A Flutter-based AI diet management app. Take a photo of your meal and Claude automatically analyzes calories and nutrients, then provides personalized diet recommendations based on your health goals.

---

## ✨ Features

- 📸 **Food Photo Analysis** — Snap or upload a photo; Claude Vision identifies the food and estimates calories & macros
- 🍽️ **Meal Logging** — Automatic nutrition tracking per meal (breakfast / lunch / dinner / snack)
- 🤖 **AI Personalized Recommendations** — Tailored advice based on your goal (weight loss / muscle gain / maintenance), allergies, and food preferences
- 👤 **Google Sign-In** — Supabase Auth + Google OAuth

---

## 🛠️ Tech Stack

| Area                 | Technology                                 |
| -------------------- | ------------------------------------------ |
| **Framework**        | Flutter 3.x                                |
| **State Management** | flutter_riverpod 2.x                       |
| **Backend / DB**     | Supabase (PostgreSQL + RLS)                |
| **Storage**          | Supabase Storage                           |
| **Auth**             | Supabase Auth + Google Sign-In             |
| **AI / LLM**         | Anthropic Claude API (`claude-sonnet-4-6`) |
| **Navigation**       | go_router                                  |
| **Image**            | image_picker, cached_network_image         |
| **Env**              | flutter_dotenv                             |

---

## 📁 Project Structure

```
lib/
├── main.dart                  # Entry point, loads env vars
├── app.dart                   # Routing (go_router)
├── core/
│   └── constants.dart         # Shared constants
├── models/
│   ├── food_log.dart          # Meal log model
│   └── user_profile.dart      # User profile model
├── providers/
│   ├── auth_provider.dart     # Auth state
│   ├── food_log_provider.dart # Meal log state
│   └── profile_provider.dart  # Profile state
└── services/
    ├── claude_service.dart    # Claude API calls (photo analysis / recommendations)
    └── supabase_service.dart  # Supabase CRUD
supabase/
└── schema.sql                 # DB schema (with RLS policies)
test/
├── models/
│   ├── food_log_test.dart     # FoodLog 직렬화·copyWith 테스트
│   └── user_profile_test.dart # UserProfile 직렬화·BMR 칼로리 계산 테스트
├── providers/
│   └── food_log_provider_test.dart  # todaysCaloriesProvider 테스트
├── services/
│   └── claude_service_test.dart     # ClaudeService HTTP 모킹 테스트
└── widget_test.dart           # 위젯 통합 테스트 (플레이스홀더)
```

---

## 🚀 Getting Started

### Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) 3.x or later
- [Supabase](https://supabase.com) project
- [Anthropic](https://console.anthropic.com) API key
- Google OAuth client IDs (optional)

### 1. Clone the repository

```bash
git clone https://github.com/<your-username>/MealMind.git
cd MealMind
```

### 2. Set up environment variables

Copy `.env.example` to `.env` and fill in your keys.

```bash
cp .env.example .env
```

```env
SUPABASE_URL=https://your-project.supabase.co
SUPABASE_ANON_KEY=your-anon-key
CLAUDE_API_KEY=your-anthropic-api-key
GOOGLE_IOS_CLIENT_ID=your-google-ios-client-id
GOOGLE_ANDROID_CLIENT_ID=your-google-android-client-id
GOOGLE_WEB_CLIENT_ID=your-google-web-client-id
```

### 3. Initialize the Supabase database

In the Supabase dashboard → SQL Editor, run the contents of `supabase/schema.sql`.

### 4. Install packages and run

```bash
flutter pub get
flutter run
```

---

## 📱 Platform Permissions

### iOS — `ios/Runner/Info.plist`

```xml
<key>NSCameraUsageDescription</key>
<string>Camera access is required to take food photos.</string>
<key>NSPhotoLibraryUsageDescription</key>
<string>Photo library access is required to select food images.</string>
```

### Android — `android/app/src/main/AndroidManifest.xml`

```xml
<uses-permission android:name="android.permission.CAMERA"/>
<uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE"/>
```

---

## 🧪 Testing

외부 서비스(Supabase, Claude API) 없이 순수 Dart 단위 테스트로 구성되어 있어 `.env` 없이 바로 실행할 수 있습니다.

### 전체 테스트 실행

```bash
flutter test
```

### 특정 파일만 실행

```bash
# 모델 테스트
flutter test test/models/

# Provider 테스트
flutter test test/providers/food_log_provider_test.dart

# Service 테스트 (HTTP 모킹)
flutter test test/services/claude_service_test.dart
```

### 테스트 커버리지

| 파일 | 테스트 항목 |
| ---- | ----------- |
| `test/models/food_log_test.dart` | `fromJson` / `toJson` / `toInsertJson` / `copyWith` / 왕복 보존 |
| `test/models/user_profile_test.dart` | `fromJson` / `toJson` / `targetCalories` BMR 계산 (남·여, diet/muscle 조정) / `copyWith` |
| `test/providers/food_log_provider_test.dart` | 칼로리 합산, null 처리, 로딩 상태, `ProviderContainer` 오버라이드 |
| `test/services/claude_service_test.dart` | 성공·에러 fallback, 헤더·엔드포인트 검증, JSON 추출 (앞뒤 텍스트 무시), 중첩 JSON |

### 테스트 설계 방침

- **외부 의존성 없음** — `http.MockClient`(`package:http/testing.dart`)로 Claude API HTTP 요청을 모킹, `ProviderContainer` 오버라이드로 Supabase 의존성 격리
- **ClaudeService** — 생성자에 선택적 `http.Client` 주입 인터페이스를 추가해 테스트 용이성 확보 (`client` 미전달 시 실제 `http.Client()` 사용)
- **모델 테스트** — `fromJson → toJson` 왕복 검증으로 직렬화 무결성 보장
- **BMR 계산** — Harris-Benedict 공식 수치를 직접 검증하고, `diet`·`muscle` 카테고리 보정 케이스를 각각 독립 테스트

---

## 🔬 LLM Experiment Notes

This project explores practical LLM integration patterns in a mobile app.

- **Vision analysis** — Food images are Base64-encoded and sent to Claude; the response is parsed as structured JSON (calories, macros, food name)
- **Personalized prompting** — User profile data (goal, allergies, food preferences) is injected into the system prompt to generate tailored recommendations
- **Structured output** — Claude responses are parsed into typed Flutter models for reliable UI rendering

See [`lib/services/claude_service.dart`](lib/services/claude_service.dart) for implementation details.

---

## ⚠️ Note

Make sure `.env` is listed in your `.gitignore` before pushing — it contains sensitive API keys.

---

## 📄 License

MIT
