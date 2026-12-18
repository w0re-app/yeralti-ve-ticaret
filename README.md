# Yeraltı ve Ticaret (iOS)

Oyun `Web/` klasöründe, uygulamanın içinde gelir ve `oyun://app/` adresinden açılır. Sunucu Supabase.
Codemagic `main` dalına her gönderimde derleyip TestFlight'a yükler (`codemagic.yaml`).
Xcode projesi depoda tutulmaz; Codemagic'te XcodeGen ile `project.yml`'den üretilir.
