# Mizan AI — Native Flutter Mobile App

مشروع **ميزان AI** الأصلي بـ Flutter مربوط مباشرة بنفس قاعدة بيانات **Supabase** ولوحة الإدارة (`/admin`) على **Vercel**.

## بناء ملف الـ APK تلقائياً عبر GitHub Actions (بدون تثبيت Android Studio):
1. أنشئ مستودع (Repository) جديد على GitHub باسم `mizan-ai-flutter`.
2. ارفع محتويات هذا المجلد إليه:
   ```powershell
   git init
   git add .
   git commit -m "feat: initial Mizan AI native Flutter app"
   git branch -M main
   git remote add origin https://github.com/YOUR-USERNAME/mizan-ai-flutter.git
   git push -u origin main
   ```
3. افتح تبويب **Actions** في GitHub، وانتظر اكتمال **`Build Mizan AI Native Flutter APK`** ✅ ثم حمّل ملف **`mizan-ai-flutter-apk`** وثبّته على موبايلك مباشرة!
