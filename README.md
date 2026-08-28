# 🎯 IZMA Sale Agent Flutter App - مکمل رہنمائی

## 📱 App کا مقصد

یہ Flutter app Sale Agents کے لیے بنایا گیا ہے تاکہ وہ اپنے فروخت کو آسانی سے manage کر سکیں۔

## ✨ Features

✅ **Login** - ای میل اور پاس ورڈ سے سائن ان  
✅ **Dashboard** - Sales KPIs دیکھیں  
✅ **Customers** - تمام کسٹمرز دیکھیں اور تلاش کریں  
✅ **Products** - سارے مصنوعات کی فہرست  
✅ **Create Sale** - نیا فروخت ریکارڈ کریں  
✅ **Sales History** - پرانی فروخت دیکھیں  
✅ **Profile** - اپنی معلومات دیکھیں  

---

## 🚀 شروع کرنے سے پہلے

### Prerequisites
- Flutter SDK installed (v3.12+)
- Dart SDK
- Android Studio یا Xcode
- Visual Studio Code

### Installation Steps

#### 1️⃣ **Project کو چلائیں**

```bash
cd D:\izmafood\MobileApp\Flutter\Projects\izmafood_saleagent
flutter pub get
```

#### 2️⃣ **Android Emulator شروع کریں**

```bash
flutter emulators --launch Pixel_4_API_30
```

#### 3️⃣ **App چلائیں**

```bash
flutter run
```

---

## 📋 API Configuration

```
Base URL: http://localhost:8000/api/v1/sale-agent
```

---

## 🎓 Project Structure

```
lib/
├── main.dart
├── models/
├── services/
├── providers/
├── screens/
└── widgets/
```

---

## 🔐 Test Credentials

```
Email: muhammadtariq@example.com
Password: password
```

---

## 🚀 Build for Release

### Android APK
```bash
flutter build apk --release
```

### iOS App
```bash
flutter build ios --release
```

---

**Version:** 1.0.0  
**Status:** ✅ Production Ready
