# MaishaFiti

MaishaFiti is a cross-platform wellness, fitness tracking, community, and health insurance application built with Flutter, Firebase, and Gemini AI.

## Features

- **Activity & Health Tracking**: Step counting, GPS workout route tracking, manual activity logging, journaling, and analytics charts, with wearable and Google Fit / Health Connect integration.
- **Multi-Agent AI Assistant**: An intent-routed conversational assistant (`AgentsCoordinator`) powered by Gemini that classifies queries and routes them to specialized **Fitness**, **Insurance**, or **General** agents with streaming responses and persistent chat sessions.
- **Insurance Policies & Payments**: Browse and purchase health insurance policies with Pesapal API 3.0 payment processing backed by Firebase Cloud Functions (`submitOrder`, `pesapalCallback`, `pesapalIPN`, `registerIPN`) and an in-app WebView checkout flow.
- **Social & Community**: Community feed, challenges, leaderboards, groups, and friend connections.
- **Admin & Support Console**: Built-in management interface for publishing policies and articles, viewing users, and handling support conversations and feedback.

## Tech Stack

- **Frontend**: Flutter & Dart (Android, iOS, Web, Desktop)
- **Backend & Data**: Firebase Auth, Cloud Firestore, Cloud Functions (Node.js), Firebase Storage, Firebase Hosting
- **AI**: Google Generative AI (`google_generative_ai`)
- **Health & Location**: `health`, `pedometer`, `geolocator`, `google_maps_flutter`
- **Payments**: Pesapal API 3.0

## Setup

1. **Install dependencies**:
   ```bash
   flutter pub get
   cd functions && npm install
   ```

2. **Configure Firebase**:
   Run `flutterfire configure` (or provide your own `google-services.json` and `lib/firebase_options.dart`) and place any local admin service account credentials outside version control.

3. **Configure API keys**:
   - **Gemini API**: Pass your key at build/run time:
     ```bash
     flutter run --dart-define=GEMINI_API_KEY=your_api_key_here
     ```
   - **Google Maps**: Replace `YOUR_GOOGLE_MAPS_API_KEY` in:
     - `android/app/src/main/AndroidManifest.xml`
     - `ios/Runner/AppDelegate.swift`
     - `web/index.html`

4. **Configure Pesapal Cloud Functions**:
   Set the required environment variables / Firebase secrets before deploying `functions/`:
   - `PESAPAL_ENV` (`sandbox` or `production`)
   - `PESAPAL_CONSUMER_KEY`
   - `PESAPAL_CONSUMER_SECRET`
   - `PESAPAL_IPN_ID`
   - `PESAPAL_CALLBACK_URL`
